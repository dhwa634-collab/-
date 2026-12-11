import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

async function collectUserIds(
  admin: ReturnType<typeof createClient>,
  table: "chat_messages" | "direct_messages",
  userId: string,
): Promise<string[]> {
  const ids: string[] = [];
  const pageSize = 500;
  for (let offset = 0; ; offset += pageSize) {
    let request = admin.from(table).select("id").order("id", { ascending: true });
    if (table === "chat_messages") request = request.eq("user_id", userId);
    else request = request.or(`sender_id.eq.${userId},receiver_id.eq.${userId}`);
    const { data, error } = await request.range(offset, offset + pageSize - 1);
    if (error) throw new Error(table === "chat_messages"
      ? "تعذر تجهيز رسائل الحساب للحذف."
      : "تعذر تجهيز الرسائل الخاصة للحذف.");
    const rows = data ?? [];
    ids.push(...rows.map((row) => row.id).filter(Boolean));
    if (rows.length < pageSize) break;
  }
  return ids;
}

async function deleteByIds(
  admin: ReturnType<typeof createClient>,
  table: "chat_reports" | "chat_message_reactions" | "direct_message_reactions",
  column: "message_id" | "direct_message_id",
  ids: string[],
  errorMessage: string,
) {
  for (let index = 0; index < ids.length; index += 100) {
    const { error } = await admin.from(table).delete().in(column, ids.slice(index, index + 100));
    if (error) throw new Error(errorMessage);
  }
}

async function removeUserStorage(
  admin: ReturnType<typeof createClient>,
  bucketName: string,
  userId: string,
) {
  const bucket = admin.storage.from(bucketName);

  async function collect(prefix: string): Promise<string[]> {
    const paths: string[] = [];
    let offset = 0;
    while (true) {
      const { data, error } = await bucket.list(prefix, {
        limit: 100,
        offset,
        sortBy: { column: "name", order: "asc" },
      });
      if (error) throw new Error(`تعذر فحص ملفات ${bucketName}: ${error.message}`);
      const entries = data ?? [];
      for (const entry of entries) {
        const path = `${prefix}/${entry.name}`;
        if (entry.id) paths.push(path);
        else paths.push(...await collect(path));
      }
      if (entries.length < 100) break;
      offset += entries.length;
    }
    return paths;
  }

  const paths = await collect(userId);
  for (let index = 0; index < paths.length; index += 100) {
    const { error: removeError } = await bucket.remove(paths.slice(index, index + 100));
    if (removeError) throw new Error(`تعذر حذف ملفات ${bucketName}: ${removeError.message}`);
  }
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ success: false, error: "طريقة الطلب غير مدعومة." }, 405);

  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) {
    return json({ success: false, error: "انتهت جلسة الدخول. سجّل الدخول مجدداً ثم حاول." }, 401);
  }

  let body: Record<string, unknown>;
  try {
    body = await req.json();
  } catch {
    return json({ success: false, error: "تعذر قراءة طلب حذف الحساب." }, 400);
  }
  if (body.confirm !== true) {
    return json({ success: false, error: "يجب تأكيد حذف الحساب أولاً." }, 400);
  }

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceKey) {
    return json({ success: false, error: "إعدادات الحذف الآمن غير مكتملة على الخادم." }, 503);
  }

  const admin = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const accessToken = authorization.slice("Bearer ".length).trim();

  try {
    const { data: userData, error: userError } = await admin.auth.getUser(accessToken);
    const user = userData.user;
    if (userError || !user) {
      return json({ success: false, error: "تعذر التحقق من حسابك. سجّل الدخول مجدداً." }, 401);
    }

    // Protect the reserved developer identity (@1) from accidental deletion.
    const { data: profile } = await admin
      .from("profiles").select("username").eq("user_id", user.id).maybeSingle();
    if (profile?.username === "1") {
      return json({ success: false, error: "لا يمكن حذف حساب المطوّر الأساسي المحجوز @1." }, 403);
    }

    // Collect every owned message ID in pages so large accounts are fully cleaned.
    const groupIds = await collectUserIds(admin, "chat_messages", user.id);
    const dmIds = await collectUserIds(admin, "direct_messages", user.id);

    // Remove reports and reactions linked to the account or its group messages.
    const { error: ownReportsError } = await admin
      .from("chat_reports").delete().eq("reporter_id", user.id);
    if (ownReportsError) throw new Error("تعذر حذف بلاغات الحساب.");
    await deleteByIds(admin, "chat_reports", "message_id", groupIds,
      "تعذر حذف البلاغات المرتبطة برسائل الحساب.");

    const { error: ownGroupReactionsError } = await admin
      .from("chat_message_reactions").delete().eq("user_id", user.id);
    if (ownGroupReactionsError) throw new Error("تعذر حذف تفاعلات الحساب.");
    await deleteByIds(admin, "chat_message_reactions", "message_id", groupIds,
      "تعذر حذف التفاعلات المرتبطة برسائل الحساب.");
    // Keep other students' replies, but detach them from the deleted messages.
    for (let index = 0; index < groupIds.length; index += 100) {
      const { error: repliesError } = await admin.from("chat_messages")
        .update({ reply_to_id: null }).in("reply_to_id", groupIds.slice(index, index + 100));
      if (repliesError) throw new Error("تعذر تنظيف الردود المرتبطة برسائل الحساب.");
    }

    const { error: ownDmReactionsError } = await admin
      .from("direct_message_reactions").delete().eq("user_id", user.id);
    if (ownDmReactionsError) throw new Error("تعذر حذف تفاعلات الرسائل الخاصة.");
    await deleteByIds(admin, "direct_message_reactions", "direct_message_id", dmIds,
      "تعذر حذف التفاعلات المرتبطة بالرسائل الخاصة.");

    // Delete received notifications; anonymize notifications where this user was the actor.
    const { error: notificationsError } = await admin
      .from("user_notifications").delete().eq("recipient_id", user.id);
    if (notificationsError) throw new Error("تعذر حذف إشعارات الحساب.");
    const { error: actorNotificationsError } = await admin
      .from("user_notifications")
      .update({ actor_id: null, title: "رسالة من حساب محذوف", body: "" })
      .eq("actor_id", user.id);
    if (actorNotificationsError) throw new Error("تعذر إزالة بيانات الحساب من إشعارات الآخرين.");

    // Remove user-created relationships and preserve moderation records without the deleted moderator identity.
    const { error: blocksError } = await admin.from("user_blocks").delete()
      .or(`blocker_id.eq.${user.id},blocked_id.eq.${user.id}`);
    if (blocksError) throw new Error("تعذر حذف ارتباطات الحظر.");

    const { error: muteCreatorError } = await admin.from("chat_user_mutes")
      .update({ created_by: null }).eq("created_by", user.id);
    if (muteCreatorError) throw new Error("تعذر تنظيف سجلات الإشراف.");
    const { error: banCreatorError } = await admin.from("chat_user_bans")
      .update({ created_by: null }).eq("created_by", user.id);
    if (banCreatorError) throw new Error("تعذر تنظيف سجلات الإشراف.");

    const { error: settingsError } = await admin.from("group_chat_settings")
      .update({ updated_by: null }).eq("updated_by", user.id);
    if (settingsError) throw new Error("تعذر تنظيف إعدادات الغرفة.");

    const { error: newsError } = await admin.from("news")
      .update({ published_by: null }).eq("published_by", user.id);
    if (newsError) throw new Error("تعذر فصل الأخبار عن الحساب المحذوف.");

    // Remove messages and moderation memberships before deleting the Auth identity.
    const { error: dmDeleteError } = await admin.from("direct_messages")
      .delete().or(`sender_id.eq.${user.id},receiver_id.eq.${user.id}`);
    if (dmDeleteError) throw new Error("تعذر حذف الرسائل الخاصة للحساب.");

    const { error: groupDeleteError } = await admin.from("chat_messages")
      .delete().eq("user_id", user.id);
    if (groupDeleteError) throw new Error("تعذر حذف رسائل الغرفة للحساب.");

    const { error: adminRoleError } = await admin.from("chat_admins")
      .delete().eq("user_id", user.id);
    if (adminRoleError) throw new Error("تعذر حذف صلاحيات الحساب.");

    const { error: ownMutesError } = await admin.from("chat_user_mutes")
      .delete().eq("user_id", user.id);
    if (ownMutesError) throw new Error("تعذر حذف حالة الكتم للحساب.");
    const { error: ownBansError } = await admin.from("chat_user_bans")
      .delete().eq("user_id", user.id);
    if (ownBansError) throw new Error("تعذر حذف حالة الحظر للحساب.");

    // Remove every user-owned file before deleting the Auth user.
    for (const bucket of ["avatars", "chat-media", "chat-stickers", "chat-videos", "chat-voice"]) {
      await removeUserStorage(admin, bucket, user.id);
    }

    const { error: profileError } = await admin.from("profiles")
      .delete().eq("user_id", user.id);
    if (profileError) throw new Error("تعذر حذف الملف الشخصي.");

    // Revoke sessions, then permanently delete the Supabase Auth identity.
    const { error: signOutError } = await admin.auth.admin.signOut(accessToken);
    if (signOutError) throw new Error("تعذر إنهاء جلسات الحساب بأمان.");

    const { error: deleteError } = await admin.auth.admin.deleteUser(user.id);
    if (deleteError) throw new Error("تعذر حذف حساب الدخول من الخادم.");

    return json({ success: true });
  } catch (error) {
    console.error("delete-account failed:", error instanceof Error ? error.message : "unknown error");
    return json({
      success: false,
      error: error instanceof Error ? error.message : "حدث خطأ أثناء حذف الحساب. حاول مرة ثانية.",
    }, 500);
  }
});

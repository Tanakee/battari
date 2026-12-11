// 認証コードのメール送信（Resend）
import { logger } from "firebase-functions";
import { defineSecret, defineString } from "firebase-functions/params";
import type { Purpose } from "./otp";

const RESEND_API_KEY = defineSecret("RESEND_API_KEY");
const MAIL_FROM = defineString("MAIL_FROM", {
  description: "認証コードメールの送信元アドレス（Resendで認証済みのドメインのもの）",
  default: "noreply@tanakee.com",
});

export const MAIL_SECRETS = [RESEND_API_KEY];

export async function sendOtpMail(to: string, code: string, purpose: Purpose): Promise<void> {
  // エミュレータでAPIキーを設定していないときは、送らずにログへ出す
  if (process.env.FUNCTIONS_EMULATOR === "true" && !RESEND_API_KEY.value()) {
    logger.info(`[emulator] ${to} への認証コード: ${code}`);
    return;
  }
  const who = purpose === "admin" ? "BATTARI 管理画面" : "BATTARI";
  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${RESEND_API_KEY.value()}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from: `BATTARI <${MAIL_FROM.value()}>`,
      to: [to],
      subject: `【${who}】認証コード ${code}`,
      text: [
        `${who}の認証コードは ${code} です。`,
        "",
        "有効期限は10分です。5回間違えると無効になります。",
        "心当たりがない場合は、このメールを破棄してください。",
      ].join("\n"),
    }),
  });
  if (!res.ok) {
    throw new Error(`Resend への送信に失敗しました（${res.status}）: ${await res.text()}`);
  }
}

"""Builds supabase/templates/*.html from one light REPSI TRACK layout.

Run: python tools/email/build_templates.py   then   npx supabase config push
Code-only emails (no sign-in links). The logo is served by the web app at
https://track.repsi.app/email/repsi-track-icon.png (app/web/email/).
"""
from pathlib import Path

LOGO = "https://track.repsi.app/email/repsi-track-icon.png"
OUT = Path(__file__).resolve().parents[2] / "supabase" / "templates"

EMAILS = {
    "magic_link": ("Your sign-in code",
                   "Enter this code in REPSI TRACK to sign in.", "{{ .Email }}"),
    "confirmation": ("Welcome to REPSI TRACK",
                     "Enter this code in the app to confirm your email and finish creating your account.",
                     "{{ .Email }}"),
    "recovery": ("Your recovery code",
                 "Enter this code in REPSI TRACK to get back into your account.", "{{ .Email }}"),
    "email_change": ("Confirm your new email",
                     "Enter this code in REPSI TRACK to confirm {{ .NewEmail }} as your new email.",
                     "{{ .NewEmail }}"),
    "reauthentication": ("Confirm it's you",
                         "Enter this code in REPSI TRACK to confirm this change.", "{{ .Email }}"),
    "invite": ("You're invited to REPSI TRACK",
               "You've been invited to ride with REPSI TRACK. Open the app, choose “Sign in with email” and enter this code.",
               "{{ .Email }}"),
}

FONT = "'IBM Plex Sans','Segoe UI',Roboto,Helvetica,Arial,sans-serif"
MONO = "'SF Mono',Menlo,Consolas,'Roboto Mono','Courier New',monospace"

LAYOUT = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="color-scheme" content="light only">
<meta name="supported-color-schemes" content="light only">
<title>{heading} · REPSI TRACK</title>
<style>:root{{color-scheme:light only;supported-color-schemes:light only}} .code{{-webkit-user-select:all;user-select:all}}</style>
</head>
<body style="margin:0;padding:0;background:#F4F5F7;font-family:{font};color:#17181C;">
<!-- Inbox preview shows the code, so riders can copy it from the notification. -->
<div style="display:none;max-height:0;overflow:hidden;opacity:0;">{{{{ .Token }}}} is your REPSI TRACK code. It expires in 60 minutes.&#847;&zwnj;&nbsp;&#847;&zwnj;&nbsp;&#847;&zwnj;&nbsp;</div>
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#F4F5F7;">
  <tr>
    <td align="center" style="padding:36px 16px;">
      <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:480px;">
        <tr>
          <td align="center" style="padding:0 0 22px 0;">
            <img src="{logo}" width="64" height="64" alt="REPSI TRACK" style="display:block;border:0;outline:none;border-radius:16px;margin:0 auto 12px auto;">
            <span style="font-size:20px;font-weight:800;letter-spacing:2px;color:#17181C;">REPSI</span><span style="font-size:12px;font-weight:700;letter-spacing:5px;color:#E2541B;padding-left:6px;">TRACK</span>
          </td>
        </tr>
        <tr>
          <td style="background:#FFFFFF;border:1px solid #E5E7EB;border-radius:18px;padding:32px 28px;">
            <div style="height:4px;width:48px;border-radius:2px;background:#F15A24;background:linear-gradient(90deg,#FF8A3D,#F15A24,#C9440F);margin:0 0 22px 0;"></div>
            <h1 style="margin:0 0 10px 0;font-size:22px;line-height:1.3;font-weight:700;color:#17181C;">{heading}</h1>
            <p style="margin:0 0 22px 0;font-size:15px;line-height:1.6;color:#4B5058;">{intro}</p>
            <table role="presentation" width="100%" cellpadding="0" cellspacing="0">
              <tr>
                <td align="center" style="background:#FFF4EE;border:2px dashed #F15A24;border-radius:14px;padding:18px 10px 16px 10px;">
                  <div style="font-size:11px;letter-spacing:2px;color:#A04A22;font-weight:700;margin:0 0 6px 0;">YOUR CODE</div>
                  <div class="code" style="font-family:{mono};font-size:40px;line-height:1.2;font-weight:700;letter-spacing:10px;color:#17181C;-webkit-user-select:all;user-select:all;">{{{{ .Token }}}}</div>
                  <div style="font-size:12px;color:#6B7079;margin:8px 0 0 0;">Double-click or long-press the code to copy it</div>
                </td>
              </tr>
            </table>
            <p style="margin:20px 0 0 0;font-size:13px;line-height:1.6;color:#6B7079;">The code works once and expires in 60 minutes. REPSI TRACK never sends sign-in links.</p>
            <p style="margin:10px 0 0 0;font-size:13px;line-height:1.6;color:#6B7079;">Didn't ask for this? Ignore this email — no one can get in without the code.</p>
          </td>
        </tr>
        <tr>
          <td align="center" style="padding:22px 8px 0 8px;font-size:12px;line-height:1.7;color:#8A8F98;">
            Never share this code. The REPSI team will never ask for it.<br>
            Sent to {recipient} because it was entered in REPSI TRACK.<br>
            &copy; REPSI Technologies &middot; track.repsi.app
          </td>
        </tr>
      </table>
    </td>
  </tr>
</table>
</body>
</html>
"""

for name, (heading, intro, recipient) in EMAILS.items():
    html = LAYOUT.format(heading=heading, intro=intro, recipient=recipient,
                         logo=LOGO, font=FONT, mono=MONO)
    assert "href" not in html and "ConfirmationURL" not in html, name
    (OUT / f"{name}.html").write_text(html, encoding="utf-8", newline="\n")
    print("wrote", name)

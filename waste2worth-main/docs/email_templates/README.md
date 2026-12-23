# Auth email templates

Paste into Supabase → Authentication → Emails → Templates (needs custom SMTP on).

| Template | Subject | Body |
|---|---|---|
| Confirm sign up | `فعّل حسابك في Waste2Worth – Confirm your account` | `confirm_signup.html` |
| Reset password | `تغيير كلمة السر – Reset your Waste2Worth password` | `reset_password.html` |

Links open the web app (`https://2nsary.github.io/waste2worth/app/`, the Site URL), which signs the user in
(confirm) or opens the "choose a new password" screen (reset).

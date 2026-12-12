# Run Rainlight

The working app starts with the Rainlight splash. A fresh Android installation shows onboarding even if Android restored preferences from a previous install. Android updates preserve the normal session flow once the new install marker has been created. A first-time user sees three skippable company introductions, chooses a role, then selects English or Arabic before registering. A returning verified session opens its own dashboard. After sign-out, the form remembers the last verified role and language. Tap the role on the form to switch accounts. Design previews remain available through the separate VS Code design launch profiles.

## Use the offline app

Use **Rainlight • Working app (offline)** in VS Code. The ordinary Flutter launch also uses offline mode. After onboarding, select your role and language, then tap **Use test account (abcd)** to fill the account fields. Continue with **0000**. The test workspace includes local sample records across roles. New offline registrations and their workspaces are stored on this device. Offline verification uses the on-screen test code and does not send email or SMS.

## Optional Firebase account testing

1. In the project directory, run `.\tool\start_local_accounts.ps1` if the local services are stopped. It starts the Firebase emulators and the local SMTP inbox. Leave that terminal open. Stop the emulators with Ctrl+C to export their data for the next run.
2. In VS Code select **Rainlight • Firebase emulator (optional)** and launch the Pixel emulator. Other supported local targets can use the same launch configuration. The Android emulator reaches the computer through `10.0.2.2`. For a connected Android phone, use **Rainlight • Firebase emulator on Android USB (optional)** to forward ports 15001, 19099, 18080 and 19199 automatically before launch.
3. Tap **Next** through the introductions, then **Create an account**, or tap **Skip**. Choose a role and language, then enter a username, email address and password. Existing users on a new device can use **Already registered? Sign in** from any introduction. Read the six-digit code at [Local Rainlight inbox](http://127.0.0.1:1080). Mail stays on this computer.
4. Verify the code, choose a profile photo, enter the display name and save. Sign in to the new account and verify the sign-in code to open the assigned dashboard. A returning user can sign in with their username or email and password. Each fresh sign-in requests a new email code. A restored verified session opens the section directly.

The server sends six-digit codes with a ten-minute lifetime, five attempts and a one-minute resend delay. It saves a private resized portrait and issues a Firebase session after verification. Firestore and Storage require the verified session for workspace access. Local test accounts can choose a regular work section. In a live project, staff enrollment requires a server-owned section invitation or a preassigned membership. A self-registered client can only see work shared with that client. Admin, Super Admin, HR, Manager and Team Leader use a section assigned on the server. Existing members can sign in by email to complete their first profile.

To create the preassigned test members, run `node tool/seed_emulators.mjs` while the emulators are running. Local seed emails follow `manager@rainlight.example` and use the password configured when the fixtures are provisioned.

## Outside Employees

From the Team tab, a Manager, Admin or Super Admin opens **Outside Employee access**, enters the username and mobile number with country code, and chooses a duration. The clock starts when access is granted. The employee selects **Outside Employee** on the sign-in screen and verifies their mobile with an SMS code. In the local configuration, test SMS codes appear in the [Auth emulator verification codes](http://127.0.0.1:19099/emulator/v1/projects/demo-rainlight/verificationCodes). Each assignment period has a distinct workspace identity. The employee can read their shared tasks and events until the deadline.

Firestore checks the deadline on every server read. The scheduled cleanup removes expired grant, account and membership records and the temporary Auth user. The local startup script runs the emulator cleanup every minute. Cleanup also removes a phone-only verification identity created for the guest after the last active grant on that number ends. Live use requires Phone Authentication with platform verification configured, the security rules, and the scheduled function deployed.

## Shared local test sign-in

On a credential form, tap **Use test account (abcd)** to open sign-in with the local test identity and password filled in for the selected role. Use **0000** when prompted for the `abcd` fixture. The Outside Employee fixture requires an active manager-issued grant. Regular sign-in and registration use codes from the local inbox.

Choose **Already registered? Sign in**, a role and a language. In the emulator, an explicitly provisioned test alias and PIN can sign in to separate accounts for the ten regular roles. Enter the PIN in the password field, then read the verification code in the local email inbox. For Outside Employee, choose **Use local test PIN** and verify the code in the local SMS inbox. The manager's grant must still be active.

`tool/provision_local_role_alias.mjs` reads a JSON object with name, alias, pin, mobile and minutes from standard input. It provisions an isolated sample organization in the loopback demo project. Running it again preserves active shifts and work records. Live authentication has no test alias or PIN route.

## Verification

Run `flutter analyze --no-pub`, `flutter test` and, with the local services running, `node tool/check_account_access.mjs`. On the Pixel, run `flutter test integration_test/account_access_test.dart --dart-define=USE_FIREBASE_EMULATORS=true -d emulator-5554` to test the Flutter form and persistent profile with a fixture photo. The backend check uses temporary synthetic addresses and verifies SMTP capture, membership, private photo storage and restored access for both designer sections.

Run `node tool/check_outside_access.mjs` to verify temporary access against the emulators. The Pixel flow is covered by `flutter test integration_test/outside_access_test.dart --dart-define=USE_FIREBASE_EMULATORS=true -d emulator-5554`.

## Live configuration

Real inbox delivery requires a configured Firebase project with Email/Password authentication, a deployed accountAccess function, the included access rules, and an SMTP sender. The function reads SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASSWORD, SMTP_FROM and the project's FIREBASE_WEB_API_KEY from its server environment. Keep credentials out of Flutter and source control. The app reads its Firebase client configuration from the Dart defines documented in lib/firebase_options.dart. The local launch profile uses demo-rainlight exclusively.


Local role fixtures can be provisioned with `node tool/provision_local_accounts.mjs`, which reads a JSON object containing adminUsername and password from standard input and targets only the loopback emulators. It never embeds the chosen password in the mobile build.

For live staff invitations, a trusted administrator creates `accountInvitations/{sha256(lowercaseEmail)}` with email (lowercase), role (the internal role name), active set to true and optionally a Firestore expiresAt timestamp. A successfully verified signup consumes the invitation.

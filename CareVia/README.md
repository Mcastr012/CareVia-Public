# CareVia

CareVia is an iOS SwiftUI app for clinics and independent doctors. It includes:

- Clinic authentication
- Patient management
- Appointments
- Payments
- Temporary patient access codes / QR links
- Secure patient-clinic messaging

The app code is in this repository. The backend is hosted in Firebase.

## Stack

- Swift
- SwiftUI
- Firebase Auth
- Firestore
- Google Sign-In

## Project Structure

The codebase is split by feature:

- `CareVia/App`
- `CareVia/Views/Auth`
- `CareVia/Views/Clinic`
- `CareVia/Views/PatientPortal`
- `CareVia/Views/Shared`
- `CareVia/ViewModels`
- `CareVia/Models`
- `CareVia/Support`

## Requirements

- macOS
- Xcode 17+
- iOS Simulator or Apple Developer signing for real-device testing

## Clone And Run

### Fastest way to run it

1. Download or clone this repo.
2. Open `CareVia.xcodeproj` in Xcode.
3. Wait until Xcode finishes loading packages.
4. In the top bar, choose an iPhone simulator.
5. Press the Run button.

If everything is configured correctly, the app should open.

### If it does not run, do these checks in order

1. Make sure `GoogleService-Info.plist` is inside the project.
2. Make sure the app target is `CareVia`.
3. Make sure the bundle ID is `com.marcocastro.CareVia`.
4. Make sure Firebase Auth is enabled for:
   - Email/Password
   - Anonymous
   - Google
5. Make sure Firestore Database exists.
6. Make sure Firestore rules are published.

### Clean run steps if Xcode is acting weird

1. Open the project in Xcode.
2. Click `Product` -> `Clean Build Folder`.
3. Run the app again.

### Run on a real iPhone

1. Connect your iPhone to your Mac.
2. Open the project in Xcode.
3. Select your iPhone at the top.
4. In Signing settings, choose your Apple Developer team.
5. Press Run.

If real-device build fails, that is usually an Apple signing issue, not a Firebase issue.

## Firebase

This project depends on Firebase. The backend is not created from GitHub automatically.

Whoever opens the project must either:

- use the existing Firebase project already configured for CareVia, or
- create a new Firebase project and reconfigure the app

### Current app expectations

- iOS bundle identifier: `com.marcocastro.CareVia`
- `GoogleService-Info.plist` must exist in the project root
- Google Sign-In URL scheme must match the Firebase app config

### Required Firebase services

- Authentication
- Firestore Database

### Required Auth providers

Enable these in Firebase Authentication:

- Email/Password
- Anonymous
- Google

Anonymous auth is required for parts of the patient portal flow.

### Firestore collections used

- `users`
- `patients`
- `appointments`
- `payments`
- `access_grants`
- `access_codes`
- `messages`
- `patient_profiles`

## Firestore Rules

If you are using the shared CareVia Firebase project, use the currently published rules for that project.

If you are setting up a fresh Firebase project for development, you need rules that allow:

- authenticated clinic access to clinic data
- patient portal reads for access codes / grants
- patient portal read/create access for messages and patient profiles

A permissive MVP example is:

```txt
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    function signedIn() { return request.auth != null; }
    function ownerCreate() { return signedIn() && request.resource.data.doctorId == request.auth.uid; }
    function ownerReadWrite() { return signedIn() && resource.data.doctorId == request.auth.uid; }

    match /users/{userId} {
      allow create, read, update, delete: if signedIn() && request.auth.uid == userId;
    }

    match /patients/{docId} {
      allow create: if ownerCreate();
      allow read, update, delete: if ownerReadWrite();
    }

    match /appointments/{docId} {
      allow create: if ownerCreate();
      allow read, update, delete: if ownerReadWrite();
    }

    match /payments/{docId} {
      allow create: if ownerCreate();
      allow read, update, delete: if ownerReadWrite();
    }

    match /access_grants/{docId} {
      allow create: if ownerCreate();
      allow read: if ownerReadWrite() || true;
      allow update, delete: if ownerReadWrite();
    }

    match /access_codes/{code} {
      allow read: if true;
      allow create, update, delete: if signedIn();
    }

    match /messages/{docId} {
      allow create: if ownerCreate() || true;
      allow read: if ownerReadWrite() || true;
      allow update, delete: if ownerReadWrite();
    }

    match /patient_profiles/{docId} {
      allow read, create, update: if true;
      allow delete: if signedIn();
    }
  }
}
```

This is acceptable for local development and demos, but it is too open for production.

## Google Sign-In

Google Sign-In is compiled conditionally with `GoogleSignIn-iOS`.

If Google Sign-In fails on another machine:

1. Confirm the package resolved in Xcode.
2. Confirm `GoogleService-Info.plist` is present.
3. Confirm the URL scheme in `CareVia/Info.plist` matches the plist / Firebase app.
4. Confirm Google provider is enabled in Firebase Authentication.

## Sharing The Project With Another Developer

If someone else clones this repo:

- the app code will be there
- the Firebase backend will not be recreated automatically
- they can run against the same backend if the Firebase project is still active
- they need Firebase Console access if they want to manage Auth, Firestore, rules, or app registration

Important:

- GitHub does not grant Firebase access
- Firebase collaborator access must be added separately in Firebase Console

## If You Want To Move To A New Firebase Project

Do this:

1. Create a new Firebase project.
2. Register a new iOS app with bundle ID `com.marcocastro.CareVia` or update the Xcode bundle ID to match the new Firebase app.
3. Download the new `GoogleService-Info.plist`.
4. Replace the old plist in the repo / Xcode project.
5. Update the URL scheme in `CareVia/Info.plist` if needed.
6. Enable Email/Password, Anonymous, and Google Auth providers.
7. Create Firestore and publish rules.

## Troubleshooting

### App builds but Firebase actions fail

Usually one of these is wrong:

- wrong `GoogleService-Info.plist`
- wrong Firebase project
- provider disabled in Firebase Auth
- Firestore rules blocking access

### Patient portal says access is blocked by Firestore rules

The rules do not allow patient portal reads/writes for:

- `access_codes`
- `access_grants`
- `messages`
- `patient_profiles`

### Google sign-in says `CLIENT_ID` is missing

The plist is missing, outdated, or not copied into the app target.

### Real device build fails

That is usually Apple signing, not Firebase. The developer must configure:

- team
- signing certificate
- provisioning profile

## Notes

- `GoogleService-Info.plist` is configuration, not the full backend.
- If this repository is public, keep Firestore rules tight.
- Firebase data security depends mainly on your rules, not on the plist being hidden.

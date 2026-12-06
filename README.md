# FloraLuxe

FloraLuxe is a Flutter flower-marketplace app with separate customer, admin,
and rider experiences. Firebase Authentication and Cloud Firestore are wired
for accounts, catalog, carts, and orders. Payments and other third-party
services are not connected.

## Local demo accounts

Tap a demo account on the sign-in screen, or sign in with:

| Role | Email | Password |
| --- | --- | --- |
| Admin | `admin@floraluxe.test` | `flora123` |
| Customer | `customer@floraluxe.test` | `flora123` |
| Rider | `rider@floraluxe.test` | `flora123` |

The demo accounts remain local test accounts and are not Firebase users.
Products, inventory, and orders are not preloaded; an admin can add products
after signing in. In Firebase, the Admin Products page can load eight clearly
identified starter examples; update their sample prices and stock to match the
shop. No orders are seeded. Demo account data is temporary and resets when the
app restarts.

## Firebase setup

The app uses the Firebase project configured in `lib/firebase_options.dart`.
Enable Email/Password sign-in in Firebase Authentication and create a
Cloud Firestore database before running the app. New accounts are assigned
the `customer` role. To test administrator or rider access, create the account
normally, then change `users/{uid}.role` to `admin` or `rider` in the Firebase
Console. Do not grant roles from the client app.

Firestore security rules and indexes are in `firestore.rules` and
`firestore.indexes.json`. Deploy them to the intended Firebase project with
the following command:

```powershell
firebase deploy --config firebase.deploy.json --only firestore --project floraluxe-c9df5
```

The rules restrict profile roles, product management, carts, orders, and
order-status transitions.

## App modules

- `lib/main.dart` — Firebase initialization, role routing, and app state
- `lib/data/starter_catalog.dart` — optional sample bouquet catalog for admins
- `lib/models/flora_models.dart` — product, cart, order, and demo-account models
- `lib/services/firebase_flora_repository.dart` — Firebase Authentication and
  Firestore access
- `lib/app_theme.dart` — shared plum-and-pink theme
- `lib/screens/splash_screen.dart` — branded splash screen
- `lib/screens/login_screen.dart` — sign-in and demo-account selection
- `lib/screens/customer_screens.dart` — customer home, product details,
  customization, cart, checkout, and orders
- `lib/screens/admin_screens.dart` — dashboard, products, orders, and inventory
- `lib/screens/rider_screens.dart` — delivery queue and delivery history
- `lib/widgets/common_widgets.dart` — shared interface components
- `assets/images/` — JPEG logo and floral artwork

Run the app with `flutter run`; run checks with `flutter analyze` and
`flutter test`.

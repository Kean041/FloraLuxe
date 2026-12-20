# FloraLuxe

FloraLuxe is a Flutter flower-marketplace app with separate customer, admin,
and rider experiences. Firebase Authentication and Cloud Firestore are wired
for accounts, catalog, carts, and orders. Payments and other third-party
services are not connected.

## Accounts and catalogs

Use **Get Started** and enter your email and password. The login screen has
no demo selector. All roles sign in through Firebase Authentication.
The Firestore profile at `users/{uid}` determines the role. Florists use
an account with the `admin` role to manage listings in `products`. Customers
subscribe to that same collection and receive changes while the shop is open.
The offline accounts and device catalog are reserved for tests with
`firebaseEnabled: false`.

### Manage riders

1. In **Create Account**, select **Request rider access** before choosing
   **Create**. The applicant can shop as a customer while waiting.
2. The florist opens **Manage Riders** from the dashboard scooter icon or
   the profile menu. Under **Pending rider requests**, verify the applicant's
   name and email. Select the check mark to approve or the X to decline,
   then confirm. Declined applicants keep their customer accounts.
3. Once approved, sign out and back in with the same email and password
   to open the rider dashboard.

Florists can still use **Find account** to approve existing customers by
email. Deploy the updated Firestore rules before enabling registration with
rider requests. The profile stores `riderRequested: true` until review.

The approved list also lets the florist return a rider to customer access.
Finish all assigned deliveries first. Removing access keeps the account,
password and order history.

### Try a complete delivery

1. Sign in as a Firebase florist and add a bouquet with available stock.
2. Sign in as a customer. Choose a bouquet and check out with a recipient,
   Philippine mobile number, Davao City address and future delivery time.
   GCash generates an internal reference only. The app does not process funds.
3. Sign back in as the florist. Open Orders, start preparation and assign a rider.
4. As the assigned rider, accept the order, select **Pick up order** and
   complete the handoff. For cash on delivery, collect the amount shown.
5. Select **Mark delivered** and take or choose a photo of the bouquet at
   the drop-off. Keep faces, addresses and other private details out of frame.
   Check the preview and select **Confirm delivery**.
6. As the customer, open Orders to view the proof and review the product.

### Proof of delivery

Riders can take a photo on Android and iOS or choose an existing image on all
supported platforms. The app removes EXIF data and compresses the image to a
JPEG of at most 900 pixels per side and 300 KiB. An internet connection is
required to confirm delivery. If saving fails, the rider can retry with the
same photo while the dialog is open.

The assigned rider can open **View proof of delivery** in History. The
ordering customer and florists can open it in Orders. The viewer displays
the photo, order number, rider and recorded delivery time. Older deliveries
without photos remain readable.

Firestore saves the photo in `orders/{orderId}/proof/delivery` alongside the
final status change in one transaction. The photo loads only when requested.
Rules require the assigned rider, a picked-up order, a server timestamp and
a size-limited JPEG header. Clients cannot replace a submitted photo. Use
the updated rider app with these rules. Older versions cannot confirm delivery.

### Florist dashboard

The four dashboard cards open the catalog, all orders, the preparation queue
and delivered orders. The low-stock row opens filtered inventory. The profile
dropdown lets you edit your display name, sign out and set the low-stock
threshold and reporting period. These preferences are saved per account on
the device.

The sales report uses delivered orders only. It uses the final status update
time or the scheduled delivery date for older records without an update time.
Total collected includes delivery fees. Export PDF saves the selected period
with a product breakdown and order ledger, omitting customer details.

Stock and prices support two decimal places. Customers buy whole bouquets,
so 3.75 units allows three purchases and leaves 0.75 units in inventory.

Add or replace photos in the product dialog. Photos are resized to a maximum
of 900 pixels per side and stored as JPEGs up to 300 KB with the product.
Listings without a photo use bundled illustrations. DM Serif Display and
Roboto licenses are in `assets/fonts/`.

## Firebase setup

The app uses the Firebase project configured in `lib/firebase_options.dart`.
Enable Email/Password sign-in in Firebase Authentication and create a
Cloud Firestore database before running the app. New accounts are assigned
the `customer` role. To set up the first florist, register the account and
set its `users/{uid}.role` to `admin` in the Firebase Console. That florist
can approve registered riders in the app.

Password recovery uses Firebase Authentication. Configure the reset email
template and authorized domains for the shop's project before release.

Checkout uses a Firestore transaction on the current Firebase plan. It reads
the signed-in customer's profile, saved cart and current products before
writing the order, reducing stock and clearing the purchased cart together.
Favorites are preserved. Firestore rules verify the customer, prices, custom
bouquet options, quantities, delivery fee and stock updates at commit time.
No Cloud Function is required by the Flutter checkout.

An order supports up to four distinct lines, including custom bouquets, to
stay within the rules evaluation limits. Each catalog line can contain up
to 99 units subject to available stock. Keep the line limit, prices and fees
in the Dart model and Firestore rules synchronized. Use the updated app and
rules together. Existing orders remain readable.

Deploy only the rules after testing with the emulator.

```powershell
firebase deploy --config firebase.deploy.json --only firestore:rules --project floraluxe-c9df5
```

## App modules

- `lib/main.dart` — Firebase initialization, role routing, and app state
- `lib/data/starter_catalog.dart` — initial local florist catalog
- `lib/models/flora_models.dart` — product, cart, order and account models
- `lib/services/firebase_flora_repository.dart` — Firebase Authentication and
  Firestore access
- `lib/app_theme.dart` — shared plum-and-pink theme
- `lib/screens/splash_screen.dart` — branded splash screen
- `lib/screens/login_screen.dart` — sign-in, registration and password recovery
- `lib/screens/customer_screens.dart` — customer home, product details,
  customization, cart, checkout, and orders
- `lib/screens/admin_screens.dart` — florist navigation, products, orders, and inventory
- `lib/screens/admin_dashboard.dart` — metrics, sales filters, profile, and settings
- `lib/screens/product_editor.dart` — product form and photo processing
- `lib/services/sales_report.dart` — delivered sales calculations and PDF export
- `lib/screens/rider_screens.dart` — delivery queue and delivery history
- `lib/widgets/common_widgets.dart` — shared interface components
- `assets/images/` — JPEG logo and floral artwork

Run the app with `flutter run`; run checks with `flutter analyze` and
`flutter test`.

## Local checks

From the Flutter project directory, use Node 22 for the function dependencies
and a Firebase CLI with Java 21 or newer for the Firestore emulator.

```powershell
flutter analyze
flutter test
npm --prefix functions ci
node --test functions/test/order_logic.test.js
firebase emulators:exec --only firestore --config firebase.deploy.json --project demo-floraluxe "node --test functions/test/*.test.js"
```

The emulator test runs the checkout handler against a local database and
exercises the rules as customers, admins and riders. It skips outside a
loopback emulator.

# Supabase scripts by purpose

## Existing Food to Go project

If you already applied step 8, run
[Feedback workflow and approval cleanup](09_feedback_workflow_and_approval_cleanup.sql).
If you skipped earlier upgrades, apply the missing scripts in the order below.
Paste each SQL file into Supabase SQL Editor and run it separately.

Use the upgrade scripts for an existing database with accounts, orders, or
uploads. The live-count upgrade adds a read policy and enables Realtime for
stall order statuses. Step 8 numbers existing orders. Step 9 keeps archived
reports and concerns in their own lists. Applying either upgrade does not
delete data. The app asks for confirmation before permanently deleting an
account or archived report or concern.

Deleting an account from **User Accounts** removes its sign-in and any
linked orders and reports. Uploaded files stay in Storage under the
administrator's ownership. Use another admin account to delete your own.
Deleting a completed or cancelled pickup ticket only hides it from that
student's or stall's list.

## New project and upgrade order

For a new project, start at step 1. For an existing project, start at the first
missing upgrade.

| Step | Script | Purpose |
| --- | --- | --- |
| 1 | [Base schema](01_base_schema.sql) | Create the app tables, access policies, and image storage buckets. |
| 2 | [Admin and student features](02_admin_and_student_features.sql) | Add stall approvals, favorite analytics, reports, and notifications. |
| 3 | [Stall signup](03_stall_signup.sql) | Let stall owners request a storefront by name during signup. |
| 4 | [Mobile features](04_mobile_features.sql) | Add approval status, stall hours, pickup estimates, and ordering updates. |
| 5 | [Feedback, tickets, and stall photos](05_feedback_tickets_and_stall_photos.sql) | Add private submission history, admin ticket management, and stall photos. |
| 6 | [Purchase options](06_purchase_options.sql) | Allow Solo-only and Meal-only menu items and match pickup alerts to the correct stall. |
| 7 | [Live stall order counts](07_live_stall_order_counts.sql) | Update New, Preparing, and Ready counts for the assigned stall. |
| 8 | [Pickup tickets and account management](08_pickup_tickets_and_account_management.sql) | Number existing and new orders, add cancellation and ticket removal, and enable administrator account deletion. |
| 9 | [Feedback workflow and approval cleanup](09_feedback_workflow_and_approval_cleanup.sql) | Archive resolved reports and concerns and remove declined requests from the active approvals list. |

## Run separately as needed

| Task | File | When to use it |
| --- | --- | --- |
| Add an administrator | [Add admin](admin_add_account.sql) | Create and confirm a dedicated account in Supabase Authentication. Replace the example email, run the script, then sign out and back in. |
| Enforce school email signup | [USJ-R email hook](auth_require_usjr_email.sql) | Run this if you want Supabase to enforce school email signup for students and faculty. Then enable the function as the Before User Created auth hook. |
| Import menu data | [Food items CSV](data_food_items.csv) | Import into the `food_items` table through Table Editor if needed. Make sure each `stall_id` already exists and the food IDs are unused. |

## Run locally

The app uses the configured Supabase project by default. To use another project,
supply its URL and publishable key when you run the app.

```powershell
flutter run -d windows `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

## Deploying the web app to Netlify

The repository-root `netlify.toml` configures the Flutter project directory,
web build, and SPA fallback. Push the repository to GitHub and import it in
Netlify; Netlify reads this configuration and publishes `food_to_go/build/web`.
The build script installs Flutter 3.44.1 if it is not already available.

Optionally add `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` in Netlify's
environment variables to override the defaults. These are client-side values;
never add a Supabase service-role/secret key to a Flutter web build.

In Supabase Authentication URL Configuration, set the Site URL to the
deployed Netlify URL and add that site's redirect URL, for example
`https://YOUR-SITE.netlify.app/**`, to the allowed Redirect URLs. Web signups
now send confirmation links back to the current site instead of localhost.
For Android and iOS confirmation and password recovery, add
`foodtogo://auth/callback` to the same allowed Redirect URLs. Open recovery
links on the app or browser that requested them so Supabase can verify the
original request.

The app loads catalog data and stores favorites, likes, and orders in
Supabase. The cart remains a temporary in-memory draft until checkout. Order
prices are recalculated from the current menu in the database when an order is
placed. Interface text, visual styling, and application behavior remain code
configuration rather than database records.

The SQL script also creates the public `food-images` Storage bucket. Stall
owners can choose an image from the Add/Edit Menu Item form; it is uploaded
under that stall's folder, then the returned public URL is saved in the menu
row when the form is saved. Images must be JPG, PNG, WebP, or GIF and at most
5 MB. Storage upload policies require the user's approved `app_metadata`
storefront assignment.

Regular users and approved Food Stall owners can open **My Profile** from
their dashboard to edit their name, phone number, and profile photo. Profile
details are saved in the signed-in user's Supabase Auth metadata. Food Stall
owners can additionally edit their assigned storefront's name, description,
business phone, and contact email; the storefront assignment itself remains
administrator-managed. Profile photos are stored in the public `profile-images`
bucket, with uploads restricted to each authenticated user's own folder.

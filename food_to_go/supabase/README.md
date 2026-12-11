# Supabase data setup

1. Open the Supabase project's SQL Editor and run `schema.sql`.
   This creates `public.food_items` and the other tables, adds editable
   storefront contact fields, and creates the food and profile image buckets.
   The script can be rerun to apply these additions to an existing project. If
   the app still reports a missing table after the script
   completes, run `NOTIFY pgrst, 'reload schema';` in the SQL Editor and wait
   briefly for the API schema cache to refresh.
2. After the upgrades in step 4, stall owners enter their stall name when
   signing up. Admins review and approve the request in the app. Each storefront
   can have one owner account. Approved stall owners can add menu items from
   their dashboard.
3. Configure the `allow_usjr_email` auth hook with
   `allow_usjr_email.sql` if the project uses that hook.
4. Run `upgrade_admin_and_student.sql` in the same SQL Editor after
   `schema.sql`. It installs the approval, favorite analytics, feedback,
   and notification changes. On an existing project, run only the upgrades
   that are still missing, in the order listed here. Then run
   `upgrade_stall_signup.sql` to enable named stall
   requests and one-click approval. If the earlier upgrade is already installed,
   only the stall signup upgrade is needed for that change. Apply
   `upgrade_mobile_features.sql` after the signup upgrade for the current
   mobile build. Then apply `upgrade_feedback_and_stall_photos.sql` to enable
   private submission history, ticket archiving and deletion, and storefront photos. It adds declined requests, stall hours, pickup estimates,
   reorder support, and daily sales. Existing accounts, orders, and menus are retained.
   Finally apply `upgrade_purchase_options.sql` for Solo-only and Meal-only
   menu items and exact stall matching in pickup alerts.
   Apply `upgrade_live_stall_orders.sql` for live stall dashboard counts.
   The migration adds owner-only read access to order status rows and enables
   Supabase Realtime for that table. The app can also refresh counts by polling.
5. Create an account in Supabase Authentication, then edit the email in
   `add_admin.sql` and run that file separately. Use a dedicated account for
   administration. Sign out and back in after changing the role.
6. To run locally, use VS Code as usual. The existing project's Supabase URL
   and publishable key are configured as defaults. To override them for
   another project, supply them at build/run time:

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

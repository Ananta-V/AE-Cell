# AE-CELL
Deploy the contents of site/ to your static host. No build is required.
For local preview run python3 -m http.server 8080 --directory site and visit http://localhost:8080.
Submissions go to the live database, including during local previews.

In Supabase Table Editor select ae_private, then registrations. The first submission per normalized email is retained. Email and WhatsApp notifications are not configured.

The existing project is configured. Only for a new empty Supabase project, run supabase/setup.sql once in SQL Editor, then change SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY in site/register.html. Keep secret keys out of the website.

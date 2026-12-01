# Dave's AddOns — GitHub Pages Website

A classic dark Vanilla WoW themed static site for promoting Dave's AddOns with CurseForge links and PayPal donations.

## How to Customize Links
Open `config.js` and edit:
1. `paypalUrl` — paste your real `https://www.paypal.me/...` or PayPal Donate link.
2. `githubUrl` — paste your GitHub profile URL.
3. `curseforgeUrl` — paste each addon's CurseForge URL as you upload them (leave `""` for ones not published yet and the button automatically shows "CurseForge Link Coming Soon").

## How to Host Free on GitHub Pages
1. Create a new public repository on GitHub (e.g., `daves-addons`).
2. Upload the contents of this `DavesWebsite/` folder (`index.html`, `styles.css`, `config.js`, `images/`).
3. In the GitHub repo, go to **Settings → Pages → Build and deployment → Source: Deploy from a branch**, pick **`main`** and **`/ (root)`**, and click **Save**.
4. Within ~1 minute your site will be live at `https://<your-github-username>.github.io/daves-addons/`.

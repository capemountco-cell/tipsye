# Tipsy

Build "OpenSEO" — a self-serve SEO research platform in the spirit of Semrush and Ahrefs, but focused and pay-as-you-go instead of a bloated suite. This is phase 1: build the full app shell plus a working Keyword Research module. Do not build every module deeply yet — scaffold the others as routes with empty states.

CORE CONCEPT
The user brings their own DataForSEO API key. All SEO data comes from the DataForSEO API. Store the key server-side as a secret, never in client code. Until a key is configured, every data view runs on realistic mock data so the UI is fully explorable.

MODULES (left sidebar nav)
1. Dashboard — overview cards: tracked domains, keywords monitored, average position, backlink count, last crawl date.
2. Keyword Research — BUILD THIS FULLY. Search box for a seed keyword + country/language selectors. Results table: keyword, monthly search volume, keyword difficulty (0-100), CPC, competition, trend sparkline. Sortable columns, filter by volume range and difficulty range, CSV export.
3. Rank Tracking — add a domain + keyword list, table of current position, change vs last check, best/worst position. Empty state for now.
4. Competitor Insights — enter a competitor domain, show overlapping keywords and traffic estimate. Empty state.
5. Backlinks — referring domains, anchor text, domain rating, first seen / lost. Empty state.
6. Site Audit — crawl a URL, list issues by severity (critical / warning / notice). Empty state.
7. AI Visibility — track whether a domain gets cited in AI answer engines. Empty state.
8. Settings — field to save the DataForSEO API key, plus a connection test button.

BACKEND
Set up the database with tables for projects (a tracked domain), keywords, rank_history, backlinks, and audit_runs. Create a backend function that proxies DataForSEO requests so the key stays server-side. Cache responses so repeat lookups don't re-bill the API — DataForSEO charges per request, so show an estimated cost per query in the UI before the user runs it.

DESIGN — follow this exactly
Plain and highly readable. Off-white or very light grey background (#f6f6f6 or white). Black or charcoal text (#1a1a1a). ONE neon accent color used sparingly for active nav, primary buttons, and positive/negative deltas. No gradients, no clever or moody color schemes, no dark mode by default. Dense data tables with tight row height, tabular figures for all numbers, generous whitespace around the table itself. Sidebar nav fixed left, content area scrolls. Think Linear's restraint applied to a data tool.

Start by building the shell, sidebar nav, all routes, and the Keyword Research module against mock data. Get that looking right before wiring DataForSEO.

This project was built with [Lovable](https://lovable.dev).

**Live app**: https://tipsye.lovable.app

## Build with Lovable

Continue developing this project in the [Lovable editor](https://lovable.dev/projects/151c50d3-a14c-43cd-b709-bbbd5b180557).

- **Ship faster**: describe what you want to build and Lovable handles the code.
- **Stay in sync**: every change made in Lovable is committed straight to this repository.
- **Full ownership**: this code is yours. Push to `main` on GitHub and your changes sync back into Lovable, ready for your next prompt.

## Development

Prefer working locally? You need Node.js and npm — [install with nvm](https://github.com/nvm-sh/nvm#installing-and-updating).

```sh
git clone <this-repository-url>
cd <repository-name>
npm i
npm run dev
```

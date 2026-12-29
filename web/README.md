# Truce site

Public site for Truce ($TRUCE): https://truce.live

```bash
npm install
npm run dev
```

Production static export:

```bash
npm run build
```

`next build` writes `out/`, including `CNAME` (`truce.live`) for GitHub Pages. The repository workflow `.github/workflows/deploy-pages.yml` deploys that folder on push to `main`.

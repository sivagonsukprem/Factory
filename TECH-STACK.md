# Factory ERP — Technology Stack

## Architecture: Monorepo, Self-hosted, On-premise friendly

---

## Frontend

| Layer | Technology | Why |
|---|---|---|
| Framework | **Next.js 14** (React) | SSR, routing, API routes built-in |
| UI Library | **Tailwind CSS** + **shadcn/ui** | Fast, consistent enterprise UI |
| State | **Zustand** | Lightweight, easy global state |
| Tables | **TanStack Table v8** | Powerful data grid for ERP |
| Charts | **Recharts** | PO volume, stock charts |
| PDF View | **PDF.js** | In-browser PDF viewer |
| Forms | **React Hook Form** + **Zod** | Type-safe form validation |
| Icons | **Lucide React** | Clean icon set |

---

## Backend

| Layer | Technology | Why |
|---|---|---|
| Runtime | **Node.js 20 LTS** | Stable, wide ecosystem |
| Framework | **Fastify** | Faster than Express, TypeScript-first |
| ORM | **Drizzle ORM** | Type-safe SQL, migration support |
| Validation | **Zod** | Shared with frontend |
| Auth | **JWT + Refresh tokens** | Stateless, scalable |
| File Upload | **Multer** + **MinIO SDK** | Stream to object storage |
| Queue | **BullMQ** (Redis) | Background jobs (scan, notify) |
| WebSocket | **Socket.io** | Real-time notifications |

---

## Database

| Technology | Role |
|---|---|
| **PostgreSQL 15** | Primary database (all tables) |
| **Redis 7** | Session cache, queue, real-time |
| **MinIO** | File/document object storage (S3-compatible) |

---

## Document & Scanning

| Technology | Role |
|---|---|
| **Tesseract.js** | OCR — extract text from scanned images |
| **sharp** | Image processing (resize, optimize TIFF/JPG) |
| **pdfmake** | Generate PO PDF documents |
| **TWAIN / WIA** | Scanner integration (Windows factory PC) |
| **QRCode.js** | QR code generation for items/docs |
| **ZXing** | Barcode scanner (browser camera) |

---

## Infrastructure & DevOps

| Technology | Role |
|---|---|
| **Docker + Docker Compose** | Container deployment |
| **Nginx** | Reverse proxy, SSL termination |
| **GitHub Actions** | CI/CD pipeline |
| **PM2** | Node.js process manager |
| **Restic** | Automated database & file backups |

---

## Development Tools

| Technology | Role |
|---|---|
| **TypeScript** | Full-stack type safety |
| **Vitest** | Unit & integration testing |
| **Playwright** | E2E browser testing |
| **ESLint + Prettier** | Code quality |
| **Drizzle Kit** | DB migrations CLI |

---

## Deployment Options

### Option A — On-premise (Recommended for factory)
```
Factory Server (Windows/Linux)
  └── Docker Compose
       ├── Next.js app         :3000
       ├── Fastify API         :4000
       ├── PostgreSQL          :5432
       ├── Redis               :6379
       ├── MinIO               :9000
       └── Nginx (proxy)       :80 / :443
```

### Option B — Cloud (Azure / AWS)
```
Azure App Service (Next.js + API)
Azure PostgreSQL Flexible Server
Azure Blob Storage (instead of MinIO)
Azure Redis Cache
Azure Container Registry (Docker images)
```

---

## Phase Rollout Plan

| Phase | Scope | Duration |
|---|---|---|
| Phase 1 | Login, Document Management, Archive, Scanning | 6 weeks |
| Phase 2 | Purchase Order, Supplier Management, PO Approval | 6 weeks |
| Phase 3 | Warehouse Stock, Barcode/QR integration | 4 weeks |
| Phase 4 | Production Orders, Material Planning | 6 weeks |
| Phase 5 | Reports, Dashboard analytics, Mobile scan | 4 weeks |

**Total: ~26 weeks (6 months)** for full ERP replacement

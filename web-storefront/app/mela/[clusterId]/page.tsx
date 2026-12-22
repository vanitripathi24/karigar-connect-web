import Link from "next/link";
import { fetchClusterProducts, displayPhotoUrl } from "@/lib/gateway";

// The "QR standee" destination for Mela Mode (Phase 8): scanning a cluster's
// physical standee (or, for the local demo, just visiting this URL) lists
// that cluster's live storefront listings.
export default async function MelaPage({ params }: { params: Promise<{ clusterId: string }> }) {
  const { clusterId } = await params;
  const products = await fetchClusterProducts(clusterId);

  return (
    <main className="mx-auto max-w-4xl px-4 py-8">
      <Link href="/" className="text-sm text-terracotta">
        ← KarigarConnect
      </Link>
      <h1 className="mt-2 font-serif text-3xl font-bold text-terracotta">Mela Standee</h1>
      <p className="mt-1 text-charcoal/70">
        Scan-to-browse: every published listing from this craft cluster, live.
      </p>

      <div className="mt-6 grid grid-cols-2 gap-4 sm:grid-cols-3">
        {products.map((p) => {
          const photo = displayPhotoUrl(p);
          return (
            <Link
              key={p.id}
              href={`/product/${p.id}`}
              className="rounded-xl border border-black/10 bg-white p-2 shadow-sm transition hover:shadow-md"
            >
              <div className="aspect-square overflow-hidden rounded-lg bg-terracotta/10">
                {photo ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img src={photo} alt={p.title_en ?? ""} className="h-full w-full object-cover" />
                ) : (
                  <div className="flex h-full w-full items-center justify-center text-terracotta/40">no photo</div>
                )}
              </div>
              <p className="mt-2 truncate text-sm font-semibold">{p.title_en ?? "Untitled"}</p>
              <p className="text-xs text-charcoal/60">{p.artisan_name}</p>
              <p className="text-sm font-bold text-terracotta">{p.final_price ? `₹${p.final_price}` : "—"}</p>
            </Link>
          );
        })}
      </div>

      {products.length === 0 && (
        <p className="mt-6 text-sm text-charcoal/60">
          No published listings for this cluster yet.
        </p>
      )}
    </main>
  );
}

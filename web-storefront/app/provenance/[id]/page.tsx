import Link from "next/link";
import { notFound } from "next/navigation";
import QRCode from "qrcode";
import { fetchProduct, displayPhotoUrl } from "@/lib/gateway";
import PlayStoryButton from "@/app/components/PlayStoryButton";

export default async function ProvenancePage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const product = await fetchProduct(id);
  if (!product || !product.qr_code_id) notFound();

  const photo = displayPhotoUrl(product);
  const qrDataUrl = await QRCode.toDataURL(`http://localhost:3000/provenance/${id}`, {
    margin: 1,
    color: { dark: "#8b3a0f", light: "#f4ede4" },
  });

  return (
    <main className="mx-auto min-h-screen max-w-md bg-white px-4 pb-12 shadow-xl">
      <header className="flex items-center justify-between py-4">
        <Link href={`/product/${id}`} className="text-sm text-terracotta">
          ← Back to listing
        </Link>
        <span className="rounded-full bg-terracotta/10 px-2 py-0.5 text-[11px] font-bold text-terracotta">
          {product.qr_code_id}
        </span>
      </header>

      <h1 className="font-serif text-2xl font-bold text-terracotta">Provenance Passport</h1>
      <p className="mt-1 text-sm text-charcoal/60">Verified origin &amp; maker story</p>

      <div className="mt-6 flex flex-col items-center gap-2 rounded-2xl border border-black/10 p-6">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={qrDataUrl} alt="Provenance QR code" className="h-40 w-40" />
        <p className="text-xs text-charcoal/50">Scan to verify this product&apos;s origin</p>
      </div>

      <div className="mt-6 flex gap-3 rounded-xl border border-secondary/40 bg-gradient-to-br from-white to-sand p-4 shadow-sm">
        <div className="h-16 w-16 flex-shrink-0 overflow-hidden rounded-full border-2 border-terracotta bg-white">
          {photo && (
            // eslint-disable-next-line @next/next/no-img-element
            <img src={photo} alt={product.artisan_name} className="h-full w-full object-cover" />
          )}
        </div>
        <div className="flex-1">
          <h2 className="font-serif text-base font-bold">{product.artisan_name}</h2>
          <p className="text-sm font-semibold text-terracotta">{product.craft_type}</p>
          <p className="text-xs text-charcoal/60">{product.artisan_location}</p>
        </div>
      </div>

      {product.voice_story_text && (
        <div className="mt-4 rounded-xl border border-black/10 p-4 shadow-sm">
          <p className="text-sm italic text-charcoal/80">&ldquo;{product.voice_story_text}&rdquo;</p>
          <div className="mt-3">
            <PlayStoryButton text={product.voice_story_text} />
          </div>
        </div>
      )}

      <div className="mt-4 flex items-center gap-2 rounded-xl border border-sage/40 bg-sage/10 p-4">
        <span className="text-xl">{product.gi_tag_verified ? "✅" : "ℹ️"}</span>
        <div>
          <p className="text-sm font-bold text-sage">
            {product.gi_tag_verified ? "GI Tag Verified" : "No GI Tag on File"}
          </p>
          {product.gi_tag && <p className="text-xs text-charcoal/60">{product.gi_tag}</p>}
        </div>
      </div>
    </main>
  );
}

"use client";

import { useState } from "react";
import { GATEWAY_URL } from "@/lib/gateway";

export default function BuyBar({
  listingId,
  price,
}: {
  listingId: string | null;
  price: string | null;
}) {
  const [qty, setQty] = useState(1);
  const [status, setStatus] = useState<"idle" | "placing" | "placed" | "error">("idle");

  async function buyNow() {
    if (!listingId) return;
    setStatus("placing");
    try {
      const res = await fetch(`${GATEWAY_URL}/orders`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ listing_id: listingId, quantity: qty, buyer_name: "Demo Buyer" }),
      });
      if (!res.ok) throw new Error(String(res.status));
      setStatus("placed");
    } catch {
      setStatus("error");
    }
  }

  return (
    <div className="fixed inset-x-0 bottom-0 z-50 mx-auto max-w-md border-t border-black/10 bg-white/95 px-4 py-3 backdrop-blur">
      <div className="h-1 w-full rounded-full bg-gradient-to-r from-terracotta via-ochre to-terracotta" />
      <div className="mt-3 flex items-center gap-3">
        <div className="flex items-center rounded-xl border border-black/10 p-1">
          <button
            className="h-7 w-7 text-charcoal/70"
            onClick={() => setQty((q) => Math.max(1, q - 1))}
            aria-label="Decrease quantity"
          >
            −
          </button>
          <span className="w-6 text-center font-bold">{qty}</span>
          <button className="h-7 w-7 text-charcoal/70" onClick={() => setQty((q) => q + 1)} aria-label="Increase quantity">
            +
          </button>
        </div>
        <button
          disabled={!listingId || status === "placing"}
          onClick={buyNow}
          className="flex-1 rounded-xl bg-terracotta py-3 font-bold text-white shadow-md transition active:scale-95 disabled:opacity-50"
        >
          {status === "placed"
            ? "Order placed ✓"
            : status === "placing"
              ? "Placing order…"
              : `Buy Now${price ? ` · ₹${price}` : ""}`}
        </button>
      </div>
      {status === "error" && <p className="mt-1 text-xs text-brick-red">Could not place order — try again.</p>}
      {!listingId && <p className="mt-1 text-xs text-charcoal/50">Not published to the storefront channel yet.</p>}
    </div>
  );
}

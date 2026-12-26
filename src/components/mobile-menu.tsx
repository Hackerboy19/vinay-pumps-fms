"use client";

import { useRef, type MouseEvent, type ReactNode } from "react";

import { CloseIcon, MenuIcon } from "./icons";

/**
 * On a phone the left menu slides in over the page. A native <dialog> gives
 * the focus trap, the Esc key and the dimmed backdrop without extra code.
 */
export function MobileMenu({
  openLabel,
  closeLabel,
  children,
}: {
  openLabel: string;
  closeLabel: string;
  children: ReactNode;
}) {
  const dialog = useRef<HTMLDialogElement>(null);

  function onDialogClick(event: MouseEvent<HTMLDialogElement>) {
    const target = event.target as HTMLElement;
    // Close on a tap outside the menu (the backdrop) or on a menu entry.
    if (target === dialog.current || target.closest("a")) {
      dialog.current?.close();
    }
  }

  return (
    <div className="lg:hidden">
      <button
        type="button"
        aria-label={openLabel}
        aria-haspopup="dialog"
        onClick={() => dialog.current?.showModal()}
        className="flex size-10 items-center justify-center rounded-lg border border-control bg-surface text-ink"
      >
        <MenuIcon />
      </button>

      <dialog
        ref={dialog}
        aria-label={openLabel}
        onClick={onDialogClick}
        className="m-0 h-dvh max-h-none w-[min(86vw,300px)] max-w-none overflow-y-auto bg-menu p-0 backdrop:bg-black/50"
      >
        <div className="on-menu flex justify-end px-2 pt-2">
          <button
            type="button"
            aria-label={closeLabel}
            onClick={() => dialog.current?.close()}
            className="flex size-10 items-center justify-center rounded-lg text-menu-ink hover:bg-menu-hover hover:text-white"
          >
            <CloseIcon />
          </button>
        </div>
        {children}
      </dialog>
    </div>
  );
}

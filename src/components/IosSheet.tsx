import React, { useEffect } from 'react';
import { AnimatePresence, motion } from 'motion/react';

export function IosSheet({
  open,
  onClose,
  title,
  subtitle,
  children,
}: {
  open: boolean;
  onClose: () => void;
  title: string;
  subtitle?: string;
  children: React.ReactNode;
}) {
  useEffect(() => {
    if (!open) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [open, onClose]);

  return (
    <AnimatePresence>
      {open && (
        <div
          className="fixed inset-0 z-50 flex items-end md:items-center justify-center"
          role="dialog"
          aria-modal="true"
          aria-label={title}
        >
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            transition={{ duration: 0.18 }}
            onClick={onClose}
            className="absolute inset-0 bg-ink/40 backdrop-blur-[2px]"
          />

          <motion.div
            initial={{ y: '100%', opacity: 0.9 }}
            animate={{ y: 0, opacity: 1 }}
            exit={{ y: '100%', opacity: 0.9 }}
            transition={{ type: 'spring', stiffness: 420, damping: 36, mass: 0.8 }}
            className="relative z-10 w-full max-w-[440px] md:max-w-md bg-surface border-t md:border border-line rounded-t-[28px] md:rounded-[28px] shadow-2xl overflow-hidden max-h-[85vh] flex flex-col"
          >
            {/* iOS Grabber Pill */}
            <div className="pt-2.5 pb-1 flex justify-center md:hidden">
              <span className="w-10 h-1.5 rounded-full bg-line" aria-hidden="true" />
            </div>

            <div className="px-5 pt-3 pb-3 border-b border-line flex items-center justify-between gap-3">
              <div className="flex flex-col min-w-0">
                <h2 className="font-headline text-headline-sm text-ink truncate">{title}</h2>
                {subtitle && (
                  <span className="font-body text-body-sm text-ink-2 truncate">{subtitle}</span>
                )}
              </div>
              <button
                type="button"
                onClick={onClose}
                aria-label={`Close ${title}`}
                className="w-8 h-8 rounded-full bg-surface-2 text-ink hover:bg-primary-soft flex items-center justify-center shrink-0 cursor-pointer ios-press"
              >
                <span className="material-symbols-outlined text-[18px]" aria-hidden="true">
                  close
                </span>
              </button>
            </div>

            <div className="px-5 py-4 overflow-y-auto ios-safe-bottom">{children}</div>
          </motion.div>
        </div>
      )}
    </AnimatePresence>
  );
}

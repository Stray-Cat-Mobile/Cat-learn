import { useState } from 'react';
import { usePWAInstall } from '../hooks/usePWAInstall';
import { IosSheet } from './IosSheet';

export function PWAInstallButton({
  variant = 'pill',
  alwaysShowGuide = false,
}: {
  variant?: 'pill' | 'row';
  alwaysShowGuide?: boolean;
}) {
  const { isInstallable, isInstalled, isIOS, install } = usePWAInstall();
  const [showIOSGuide, setShowIOSGuide] = useState(false);

  if (isInstalled) {
    return null;
  }

  const handleClick = async () => {
    if (isInstallable) {
      await install();
    } else {
      setShowIOSGuide(true);
    }
  };

  if (!isInstallable && !isIOS && !alwaysShowGuide) {
    return null;
  }

  return (
    <>
      {variant === 'row' ? (
        <button
          type="button"
          onClick={() => void handleClick()}
          className="w-full p-4 flex items-center justify-between gap-3 text-left hover:bg-surface-2 transition-colors cursor-pointer ios-press"
        >
          <div className="flex items-center gap-3 min-w-0">
            <div className="w-10 h-10 rounded-full bg-primary text-on-primary flex items-center justify-center shrink-0">
              <span className="material-symbols-outlined text-[20px]" aria-hidden="true">
                install_mobile
              </span>
            </div>
            <div className="flex flex-col gap-0.5 min-w-0">
              <span className="font-title text-title-md text-ink">
                {isInstallable ? 'Install Bunpro App' : 'Add to iPhone Home Screen'}
              </span>
              <span className="font-body text-body-sm text-ink-2 text-pretty">
                {isInstallable
                  ? 'Install for full-screen app launch and offline SRS reviews'
                  : 'Run full-screen like a native iOS app with offline support'}
              </span>
            </div>
          </div>
          <span
            className="material-symbols-outlined text-ink-2 text-[20px] shrink-0"
            aria-hidden="true"
          >
            chevron_right
          </span>
        </button>
      ) : (
        <button
          type="button"
          onClick={() => void handleClick()}
          className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-primary-soft text-on-primary-soft hover:bg-surface-2 font-label text-label-sm transition-colors cursor-pointer ios-press whitespace-nowrap"
        >
          <span className="material-symbols-outlined text-[16px]" aria-hidden="true">
            install_mobile
          </span>
          <span>{isInstallable ? 'Install App' : 'iOS App'}</span>
        </button>
      )}

      <IosSheet
        open={showIOSGuide}
        onClose={() => setShowIOSGuide(false)}
        title="Install on iPhone / iPad"
        subtitle="Use Bunpro full-screen as an iOS app"
      >
        <div className="flex flex-col gap-4">
          <div className="bg-surface-2 rounded-2xl p-4 flex flex-col gap-3">
            <div className="flex items-start gap-3">
              <span className="w-7 h-7 rounded-full bg-primary text-on-primary font-label text-label-sm flex items-center justify-center shrink-0">
                1
              </span>
              <p className="font-body text-body-md text-ink text-pretty">
                Open Bunpro in <strong>Safari</strong> on your iPhone or iPad and tap the{' '}
                <strong>Share</strong> icon in the bottom toolbar.
              </p>
            </div>
            <div className="flex items-start gap-3">
              <span className="w-7 h-7 rounded-full bg-primary text-on-primary font-label text-label-sm flex items-center justify-center shrink-0">
                2
              </span>
              <p className="font-body text-body-md text-ink text-pretty">
                Scroll down the iOS share sheet and tap <strong>Add to Home Screen</strong>.
              </p>
            </div>
            <div className="flex items-start gap-3">
              <span className="w-7 h-7 rounded-full bg-primary text-on-primary font-label text-label-sm flex items-center justify-center shrink-0">
                3
              </span>
              <p className="font-body text-body-md text-ink text-pretty">
                Tap <strong>Add</strong> in the top-right corner to launch Bunpro full-screen with
                offline caching and native iOS navigation.
              </p>
            </div>
          </div>

          <button
            type="button"
            onClick={() => setShowIOSGuide(false)}
            className="w-full py-3 rounded-full bg-primary text-on-primary font-label text-label-lg cursor-pointer ios-press"
          >
            Got It
          </button>
        </div>
      </IosSheet>
    </>
  );
}

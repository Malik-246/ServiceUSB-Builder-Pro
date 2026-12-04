import { CheckCircle2, AlertTriangle, Info, XCircle, X } from 'lucide-react';
import { ToastNotification } from '../types/serviceUsb';

interface ToastCenterProps {
  toasts: ToastNotification[];
  onDismiss: (id: string) => void;
}

export function ToastCenter({ toasts, onDismiss }: ToastCenterProps) {
  if (toasts.length === 0) return null;

  return (
    <div
      aria-live="polite"
      className="fixed right-4 bottom-20 z-50 flex w-full max-w-sm flex-col gap-2.5 sm:right-6"
    >
      {toasts.map((toast) => {
        const icon =
          toast.variant === 'success' ? (
            <CheckCircle2 className="h-5 w-5 shrink-0 text-emerald-400" />
          ) : toast.variant === 'warning' ? (
            <AlertTriangle className="h-5 w-5 shrink-0 text-amber-400" />
          ) : toast.variant === 'error' ? (
            <XCircle className="h-5 w-5 shrink-0 text-rose-400" />
          ) : (
            <Info className="h-5 w-5 shrink-0 text-sky-400" />
          );

        return (
          <div
            key={toast.id}
            role="status"
            className="mica-dock rounded-2xl p-3.5 text-slate-100"
          >
            <div className="flex items-start gap-3">
              {icon}
              <div className="min-w-0 flex-1">
                <div className="flex items-center justify-between gap-2">
                  <p className="text-sm font-semibold text-white">{toast.title}</p>
                  <span className="tabular-nums text-[11px] text-slate-400">
                    {toast.timestamp}
                  </span>
                </div>
                <p className="mt-1 text-xs leading-relaxed text-slate-300">
                  {toast.message}
                </p>
                {toast.channelSummary && (
                  <p className="mt-1.5 font-mono text-[11px] text-sky-300">
                    {toast.channelSummary}
                  </p>
                )}
              </div>
              <button
                type="button"
                aria-label="Закрыть уведомление"
                onClick={() => onDismiss(toast.id)}
                className="rounded-lg p-1 text-slate-400 hover:bg-white/10 hover:text-white cursor-pointer"
              >
                <X className="h-4 w-4" />
              </button>
            </div>
          </div>
        );
      })}
    </div>
  );
}

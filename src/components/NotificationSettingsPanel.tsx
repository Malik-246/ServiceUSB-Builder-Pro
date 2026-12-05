import { BellRing, Check, MessageSquare, Volume2, Webhook, Radio } from 'lucide-react';
import { NotificationSettings } from '../types/serviceUsb';

interface NotificationSettingsPanelProps {
  settings: NotificationSettings;
  onChange: (next: NotificationSettings) => void;
  onTestNotification: () => void;
}

export function NotificationSettingsPanel({
  settings,
  onChange,
  onTestNotification,
}: NotificationSettingsPanelProps) {
  const update = (patch: Partial<NotificationSettings>) => {
    onChange({ ...settings, ...patch });
  };

  const activeChannelsCount = [
    settings.windowsToast,
    settings.soundChime,
    settings.voiceAnnouncement,
    settings.browserPush,
    settings.telegramEnabled,
    settings.ntfyEnabled,
    settings.webhookEnabled,
  ].filter(Boolean).length;

  return (
    <div className="space-y-5">
      <section className="mica-card rounded-2xl p-5">
        <div className="flex flex-col justify-between gap-4 sm:flex-row sm:items-center">
          <div>
            <h1 className="text-lg font-semibold text-white">
              Система уведомлений о готовности файлов
            </h1>
            <p className="mt-0.5 text-xs text-slate-300">
              Активных каналов: <span className="tabular-nums font-semibold text-sky-300">{activeChannelsCount}</span> · Флаги каналов сохраняются в tools.json, а токены и Webhook URL — в отдельный secrets.json.
            </p>
          </div>
          <button
            type="button"
            onClick={onTestNotification}
            className="btn-glow-blue inline-flex items-center gap-2 rounded-full px-4 py-2 text-sm font-semibold cursor-pointer"
          >
            <BellRing className="h-4 w-4" />
            <span>Тест уведомления сейчас</span>
          </button>
        </div>
      </section>

      <div className="grid gap-5 lg:grid-cols-2">
        {/* Local Windows & Browser Channels */}
        <section className="mica-card rounded-2xl p-5">
          <div className="flex items-center gap-2 border-b border-white/10 pb-3">
            <Volume2 className="h-4 w-4 text-sky-300" />
            <h2 className="text-sm font-semibold text-white">
              Локальные оповещения (ПК и браузер)
            </h2>
          </div>

          <div className="mt-4 space-y-3">
            <label className="mica-subcard flex cursor-pointer items-start gap-3 rounded-xl p-3.5 transition-colors hover:border-sky-400/35">
              <input
                type="checkbox"
                checked={settings.windowsToast}
                onChange={(e) => update({ windowsToast: e.target.checked })}
                className="mt-0.5 h-4 w-4 rounded border-white/30 bg-slate-900 text-sky-400"
              />
              <div>
                <p className="text-sm font-medium text-white">
                  Системный Windows Toast (Центр уведомлений)
                </p>
                <p className="mt-0.5 text-xs text-slate-400">
                  Всплывающее баннер-уведомление Windows 10/11 через WinRT с числом скачанных программ и временем сборки.
                </p>
              </div>
            </label>

            <label className="mica-subcard flex cursor-pointer items-start gap-3 rounded-xl p-3.5 transition-colors hover:border-sky-400/35">
              <input
                type="checkbox"
                checked={settings.soundChime}
                onChange={(e) => update({ soundChime: e.target.checked })}
                className="mt-0.5 h-4 w-4 rounded border-white/30 bg-slate-900 text-sky-400"
              />
              <div>
                <p className="text-sm font-medium text-white">
                  Звуковой сигнал завершения
                </p>
                <p className="mt-0.5 text-xs text-slate-400">
                  Акустический сигнал SystemSounds + мелодичный аккорд (в браузере воспроизводится через Web Audio API).
                </p>
              </div>
            </label>

            <label className="mica-subcard flex cursor-pointer items-start gap-3 rounded-xl p-3.5 transition-colors hover:border-sky-400/35">
              <input
                type="checkbox"
                checked={settings.voiceAnnouncement}
                onChange={(e) => update({ voiceAnnouncement: e.target.checked })}
                className="mt-0.5 h-4 w-4 rounded border-white/30 bg-slate-900 text-sky-400"
              />
              <div>
                <p className="text-sm font-medium text-white">
                  Голосовое оповещение (TTS)
                </p>
                <p className="mt-0.5 text-xs text-slate-400">
                  Озвучка итога на русском языке через System.Speech в Windows (или SpeechSynthesis в студии).
                </p>
              </div>
            </label>

            <label className="mica-subcard flex cursor-pointer items-start gap-3 rounded-xl p-3.5 transition-colors hover:border-sky-400/35">
              <input
                type="checkbox"
                checked={settings.browserPush}
                onChange={(e) => update({ browserPush: e.target.checked })}
                className="mt-0.5 h-4 w-4 rounded border-white/30 bg-slate-900 text-sky-400"
              />
              <div>
                <p className="text-sm font-medium text-white">
                  Push-уведомление браузера (в симуляторе)
                </p>
                <p className="mt-0.5 text-xs text-slate-400">
                  Показывает нативный Web Notification при завершении симуляции сборки.
                </p>
              </div>
            </label>
          </div>
        </section>

        {/* Remote / Mobile Push Channels */}
        <section className="mica-card rounded-2xl p-5">
          <div className="flex items-center gap-2 border-b border-white/10 pb-3">
            <MessageSquare className="h-4 w-4 text-sky-300" />
            <h2 className="text-sm font-semibold text-white">
              Удалённые push-уведомления (на телефон)
            </h2>
          </div>

          <div className="mt-4 space-y-4">
            {/* Telegram */}
            <div className="mica-subcard rounded-xl p-3.5">
              <label className="flex cursor-pointer items-center justify-between gap-2">
                <div>
                  <p className="text-sm font-medium text-white">Telegram Bot</p>
                  <p className="text-xs text-slate-400">
                    Пришлёт сообщение, когда 30-минутная загрузка завершится на другом ПК.
                  </p>
                </div>
                <input
                  type="checkbox"
                  checked={settings.telegramEnabled}
                  onChange={(e) => update({ telegramEnabled: e.target.checked })}
                  className="h-4 w-4 rounded border-white/30 bg-slate-900 text-sky-400"
                />
              </label>

              {settings.telegramEnabled && (
                <div className="mt-3 grid gap-2.5 sm:grid-cols-2">
                  <div>
                    <label className="block text-[11px] font-medium text-slate-300">
                      Bot Token (@BotFather)
                    </label>
                    <input
                      type="text"
                      value={settings.telegramBotToken}
                      onChange={(e) => update({ telegramBotToken: e.target.value })}
                      placeholder="123456:ABC-DEF..."
                      className="mt-1 w-full rounded-lg border border-white/15 bg-slate-950/60 px-2.5 py-1.5 font-mono text-xs text-white focus:border-sky-400 focus:outline-none"
                    />
                  </div>
                  <div>
                    <label className="block text-[11px] font-medium text-slate-300">
                      Chat ID (@userinfobot)
                    </label>
                    <input
                      type="text"
                      value={settings.telegramChatId}
                      onChange={(e) => update({ telegramChatId: e.target.value })}
                      placeholder="418293012"
                      className="mt-1 w-full rounded-lg border border-white/15 bg-slate-950/60 px-2.5 py-1.5 font-mono text-xs text-white focus:border-sky-400 focus:outline-none"
                    />
                  </div>
                </div>
              )}
            </div>

            {/* ntfy.sh */}
            <div className="mica-subcard rounded-xl p-3.5">
              <label className="flex cursor-pointer items-center justify-between gap-2">
                <div className="flex items-start gap-2">
                  <Radio className="mt-0.5 h-4 w-4 shrink-0 text-sky-300" />
                  <div>
                    <p className="text-sm font-medium text-white">ntfy.sh (без регистрации и токенов)</p>
                    <p className="text-xs text-slate-400">
                      Подпишитесь на топик в приложении ntfy на iOS/Android и получайте пуши в один клик.
                    </p>
                  </div>
                </div>
                <input
                  type="checkbox"
                  checked={settings.ntfyEnabled}
                  onChange={(e) => update({ ntfyEnabled: e.target.checked })}
                  className="h-4 w-4 rounded border-white/30 bg-slate-900 text-sky-400"
                />
              </label>

              {settings.ntfyEnabled && (
                <div className="mt-3">
                  <label className="block text-[11px] font-medium text-slate-300">
                    Имя канала (ntfy.sh/topic)
                  </label>
                  <input
                    type="text"
                    value={settings.ntfyTopic}
                    onChange={(e) => update({ ntfyTopic: e.target.value })}
                    placeholder="serviceusb-my-pc"
                    className="mt-1 w-full rounded-lg border border-white/15 bg-slate-950/60 px-2.5 py-1.5 font-mono text-xs text-white focus:border-sky-400 focus:outline-none"
                  />
                </div>
              )}
            </div>

            {/* Webhook */}
            <div className="mica-subcard rounded-xl p-3.5">
              <label className="flex cursor-pointer items-center justify-between gap-2">
                <div className="flex items-start gap-2">
                  <Webhook className="mt-0.5 h-4 w-4 shrink-0 text-sky-300" />
                  <div>
                    <p className="text-sm font-medium text-white">Discord / Slack / Custom Webhook</p>
                    <p className="text-xs text-slate-400">
                      Отправка JSON-отчёта на любой HTTP POST адрес.
                    </p>
                  </div>
                </div>
                <input
                  type="checkbox"
                  checked={settings.webhookEnabled}
                  onChange={(e) => update({ webhookEnabled: e.target.checked })}
                  className="h-4 w-4 rounded border-white/30 bg-slate-900 text-sky-400"
                />
              </label>

              {settings.webhookEnabled && (
                <div className="mt-3">
                  <input
                    type="url"
                    value={settings.webhookUrl}
                    onChange={(e) => update({ webhookUrl: e.target.value })}
                    placeholder="https://discord.com/api/webhooks/..."
                    className="w-full rounded-lg border border-white/15 bg-slate-950/60 px-2.5 py-1.5 font-mono text-xs text-white focus:border-sky-400 focus:outline-none"
                  />
                </div>
              )}
            </div>
          </div>
        </section>
      </div>

      {/* Preview of how completion payload looks */}
      <section className="mica-card rounded-2xl p-4">
        <div className="flex items-center justify-between">
          <span className="text-xs font-medium text-slate-300">
            Предпросмотр сообщения о готовности (PowerShell → каналы уведомлений)
          </span>
          <span className="inline-flex items-center gap-1 text-xs text-emerald-300">
            <Check className="h-3.5 w-3.5" />
            Готово к экспорту
          </span>
        </div>
        <pre className="mt-2.5 overflow-x-auto rounded-xl border border-white/10 bg-slate-950/65 p-3 font-mono text-xs leading-relaxed text-slate-200">
{`[Флешка сервисника готова]
Готово в D: за 14:32. Скачано: 42, актуально: 0, ошибок: 0, вручную: 0.
Каналы: ${[
  settings.windowsToast && 'WinRT Toast',
  settings.soundChime && 'Звук',
  settings.voiceAnnouncement && 'Голос TTS',
  settings.browserPush && 'Browser Push',
  settings.telegramEnabled && 'Telegram',
  settings.ntfyEnabled && `ntfy.sh/${settings.ntfyTopic || 'topic'}`,
  settings.webhookEnabled && 'Webhook',
]
  .filter(Boolean)
  .join(' · ') || 'Не выбраны'}`}
        </pre>
      </section>
    </div>
  );
}

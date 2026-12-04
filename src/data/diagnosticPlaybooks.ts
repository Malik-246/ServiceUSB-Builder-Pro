export type PlaybookCategory =
  | 'bsod'
  | 'storage'
  | 'thermals'
  | 'malware'
  | 'recovery'
  | 'setup';

export interface PlaybookStep {
  title: string;
  toolName: string;
  folder: string;
  instruction: string;
}

export interface DiagnosticPlaybook {
  id: string;
  category: PlaybookCategory;
  categoryLabel: string;
  title: string;
  symptoms: string[];
  summary: string;
  steps: PlaybookStep[];
  tip: string;
}

export interface ToolCheatSheet {
  tool: string;
  folder: string;
  purpose: string;
  howToUse: string;
}

export const DIAGNOSTIC_PLAYBOOKS: DiagnosticPlaybook[] = [
  {
    id: 'bsod-crashes',
    category: 'bsod',
    categoryLabel: 'BSOD и сбои',
    title: 'Синие экраны (BSOD), внезапные перезагрузки и зависания',
    symptoms: ['Синий экран смерти', 'Спонтанный ребут', 'WHEA_UNCORRECTABLE_ERROR', 'MEMORY_MANAGEMENT'],
    summary: 'Пошаговый поиск виновника: дампы ядра -> оперативная память -> стабильность CPU/БП.',
    steps: [
      {
        title: '1. Расшифровка последнего дампа памяти',
        toolName: 'BlueScreenView / WhoCrashed',
        folder: 'Portable\\Диагностика',
        instruction:
          'Запустите BlueScreenView.exe (или WhoCrashed) и откройте свежий файл в C:\\Windows\\Minidump. Посмотрите модуль в столбце Caused By Driver (например nvlddmkm.sys — видеодрайвер, ntoskrnl.exe — память/питание).',
      },
      {
        title: '2. Полная проверка оперативной памяти (ОЗУ)',
        toolName: 'Memtest86+ / MemTest86',
        folder: 'ISO\\Memory',
        instruction:
          'Перезагрузите ПК, выберите флешку Ventoy -> ISO\\Memory -> Memtest86+. Дайте пройти минимум 1 полный проход (Pass). Любая красная ошибка = сбойная планка ОЗУ или XMP-профиль.',
      },
      {
        title: '3. Стресс-тест процессора и просадок питания',
        toolName: 'OCCT + HWiNFO',
        folder: 'Portable\\Диагностика',
        instruction:
          'Запустите HWiNFO64 (Sensors-only) и OCCT (режим Power или CPU). Следите за линиями +12V (норма 11.4–12.6V) и температурой CPU Package (выше 95°C — троттлинг/перегрев).',
      },
    ],
    tip: 'Если ошибки в дампах каждый раз разные (ntoskrnl.exe, win32k.sys, tcpip.sys) — в 80% случаев виновата битая оперативная память или нестабильный разгон/XMP.',
  },
  {
    id: 'storage-slow',
    category: 'storage',
    categoryLabel: 'Диски и память',
    title: 'ПК сильно тормозит, 100% загрузка диска, пропадает SSD/HDD',
    symptoms: ['100% диск в диспетчере', 'Фризы системы', 'Долгая загрузка Windows', 'Щелчки HDD', 'Нет места на C:'],
    summary: 'Проверка SMART, скорости чтения/записи, битых секторов и мгновенная очистка места.',
    steps: [
      {
        title: '1. Проверка состояния SMART и ресурса SSD',
        toolName: 'CrystalDiskInfo',
        folder: 'Portable\\Диагностика',
        instruction:
          'Откройте DiskInfo64.exe. Статус «Тревога» или «Плохо» (атрибуты 05 Reallocated, C5 Current Pending, C6 Uncorrectable > 0) означает физический износ накопителя — срочно спасайте данные!',
      },
      {
        title: '2. Замер реальной скорости и деградации контроллера',
        toolName: 'CrystalDiskMark',
        folder: 'Portable\\Диагностика',
        instruction:
          'Запустите тест на 1 ГБ. Если чтение SSD упало ниже 100–150 МБ/с или график скорости проваливается в ноль, накопитель перегревается или умирает NAND-память.',
      },
      {
        title: '3. Поверхностный скан (только чтение / Verify)',
        toolName: 'Victoria',
        folder: 'Portable\\Диагностика',
        instruction:
          'Запустите Victoria537 от администратора -> вкладка «Тестирование» -> Verify / Read. Оранжевые (>500 мс) и красные (>1500 мс) или синие (ERR) блоки подтверждают дефект поверхности.',
      },
      {
        title: '4. Мгновенный поиск того, что забило диск C:',
        toolName: 'WizTree',
        folder: 'Portable\\Утилиты',
        instruction:
          'Запустите WizTree64.exe — за 3 секунды покажет самые тяжёлые папки, забытые дампы, кэш браузеров и временные файлы.',
      },
    ],
    tip: 'Никогда не запускайте запись/лечение (Erase/Remap) в Victoria на диске с важными данными клиента, пока не снимете резервную копию!',
  },
  {
    id: 'gpu-thermals',
    category: 'thermals',
    categoryLabel: 'Перегрев и GPU',
    title: 'Перегрев, шум кулеров, артефакты и сбои видеокарты',
    symptoms: ['Троттлинг в играх', 'Чёрный экран при нагрузке', 'Код 43 в диспетчере', 'Выключение под нагрузкой'],
    summary: 'Снятие температур под нагрузкой и чистая переустановка видеодрайвера через DDU.',
    steps: [
      {
        title: '1. Снятие телеметрии видеокарты и PCIe',
        toolName: 'GPU-Z + HWiNFO',
        folder: 'Portable\\Диагностика',
        instruction:
          'Откройте GPU-Z -> вкладка Sensors. Оцените разницу между GPU Temperature и Hot Spot (в норме до 15°C; если >25°C — высохла термопаста или перекос охлаждения).',
      },
      {
        title: '2. Стресс-тест видеоподсистемы',
        toolName: 'FurMark',
        folder: 'Portable\\Диагностика',
        instruction:
          'Запустите FurMark на 5–10 минут, наблюдая за температурой и артефактами. Мгновенный чёрный экран или выключение ПК указывают на отвал GPU или просадку блока питания.',
      },
      {
        title: '3. Чистое удаление старого видеодрайвера',
        toolName: 'DDU (Display Driver Uninstaller)',
        folder: 'Portable\\Утилиты',
        instruction:
          'Перезагрузите Windows в Безопасный режим, запустите DDU, выберите тип устройства GPU и нажмите «Удалить и перезагрузить». После этого установите свежий драйвер.',
      },
    ],
    tip: 'При сбое драйвера NVIDIA/AMD простая переустановка поверх часто не помогает — только очистка через DDU в безопасном режиме убирает хвосты из реестра.',
  },
  {
    id: 'malware-cleanup',
    category: 'malware',
    categoryLabel: 'Вирусы',
    title: 'Вирусы, скрытые майнеры, рекламные окна и подмена браузера',
    symptoms: ['Самооткрывающиеся вкладки', 'Грузит CPU в простое', 'Не открывается Диспетчер задач', 'Блокировка антивирусов'],
    summary: 'Двухэтапная зачистка: сначала вне Windows (LiveDisk), затем проверка автозагрузки.',
    steps: [
      {
        title: '1. Лечение до запуска Windows (если система заблокирована)',
        toolName: 'Kaspersky Rescue Disk / Dr.Web LiveDisk',
        folder: 'ISO\\Antivirus',
        instruction:
          'Загрузитесь с флешки Ventoy -> ISO\\Antivirus. Запустите полную проверку системного диска — руткиты и майнеры в этом режиме не могут скрываться.',
      },
      {
        title: '2. Быстрая проверка из-под Windows без установки',
        toolName: 'KVRT + Dr.Web CureIt',
        folder: 'Portable\\Антивирусы',
        instruction:
          'Запустите KVRT.exe и выберите системный раздел + память. Дополнительно прогоните Dr.Web CureIt для перекрёстной проверки.',
      },
      {
        title: '3. Удаление рекламы (Adware) и чистка автозапуска',
        toolName: 'AdwCleaner + Sysinternals',
        folder: 'Portable\\Антивирусы / Утилиты',
        instruction:
          'Запустите adwcleaner.exe (очистит планировщик задач и ярлыки браузеров). Затем откройте Autoruns из Sysinternals Suite и снимите галочки с подозрительных записей жёлтого/красного цвета.',
      },
    ],
    tip: 'Для полного удаления навязчивых программ-рекламщиков используйте Bulk Crap Uninstaller (Portable\\Утилиты) — он вычищает остатки в реестре и AppData.',
  },
  {
    id: 'boot-recovery',
    category: 'recovery',
    categoryLabel: 'Восстановление ОС',
    title: 'Windows не грузится, нужно спасти файлы или клонировать диск',
    symptoms: ['INACCESSIBLE_BOOT_DEVICE', 'Bootmgr is missing', 'Вечное восстановление', 'Нужно перенести ОС на новый SSD'],
    summary: 'Загрузка в WinPE, резервная копия данных и восстановление загрузчика.',
    steps: [
      {
        title: '1. Загрузка в сервисную среду WinPE',
        toolName: "Sergei Strelec WinPE / Hiren's BootCD PE",
        folder: 'ISO\\WinPE',
        instruction:
          'В меню Ventoy выберите Sergei Strelec WinPE (x64). Вы получите рабочий стол Windows 11/10 PE с полным набором программ для дисков и файлов.',
      },
      {
        title: '2. Создание полного бэкапа или перенос на новый SSD',
        toolName: 'Rescuezilla / Clonezilla',
        folder: 'ISO\\Disk',
        instruction:
          'Перед любыми экспериментами с разделами снимите образ диска через Rescuezilla (простой графический интерфейс) на внешний накопитель.',
      },
      {
        title: '3. Проверка разделов и ключей перед переустановкой',
        toolName: 'GParted Live + ProduKey + WirelessKeyView',
        folder: 'ISO\\Disk / Portable\\Утилиты',
        instruction:
          'С помощью ProduKey сохраните OEM/Windows-ключи, а через WirelessKeyView выгрузите пароли Wi-Fi клиента (архив с паролем WKey4567#).',
      },
    ],
    tip: 'Если на ноутбуке Intel 11–14 поколения в установщике Windows не видно SSD — подложите драйвер из папки Drivers\\SDIO (DP_MassStorage / Intel RST VMD).',
  },
  {
    id: 'clean-install-office',
    category: 'setup',
    categoryLabel: 'Установка ОС и Office',
    title: 'Чистая установка Windows 10/11, драйверов и полного офлайн Office 2021/2024',
    symptoms: ['Новая сборка ПК', 'Чистая переустановка Windows', 'Нужен Office без интернета', 'Нет Wi-Fi после установки'],
    summary: 'Последовательность действий после распаковки системы — всё работает полностью офлайн.',
    steps: [
      {
        title: '1. Установка Windows 10 или Windows 11',
        toolName: 'Windows 11 / Windows 10 ISO',
        folder: 'ISO\\Windows',
        instruction:
          'Загрузитесь с флешки Ventoy -> ISO\\Windows. Установите чистую систему, удалив старые системные разделы (EFI, Recovery, Основной).',
      },
      {
        title: '2. Автоустановка драйверов без интернета',
        toolName: 'SDIO / SDI Classic',
        folder: 'Drivers\\SDIO (или Drivers\\SDI)',
        instruction:
          'Запустите SDIO_x64_R*.exe прямо с флешки, нажмите «Выбрать все отсутствующие» и «Установить». В первую очередь подтянутся Wi-Fi, LAN, Chipset и NVMe.',
      },
      {
        title: '3. Установка базового софта и Visual C++',
        toolName: 'Ninite + Visual C++ AIO + 7-Zip',
        folder: 'Installers\\Базовые',
        instruction:
          'Запустите VisualCppRedist_AIO_x86_x64.exe (ставит все библиотеки C++ 2005–2022 за один клик), затем 7-Zip и Ninite (или браузеры/плеер).',
      },
      {
        title: '4. Полная офлайн-установка Office 2021 или Office 2024',
        toolName: 'Microsoft Office 2021 / 2024 LTSC (Офлайн)',
        folder: 'Installers\\Office 2021 / Installers\\Office 2024',
        instruction:
          'Откройте нужную папку Office и запустите «Установить_Офлайн.cmd» от имени администратора. Все пакеты (Word, Excel, PowerPoint, Outlook, ru-ru) уже лежат внутри папки — интернет не нужен.',
      },
    ],
    tip: 'При необходимости удалённой поддержки после выдачи ПК скопируйте на рабочий стол клиента AnyDesk.exe или RustDesk из папки Installers\\Удалёнка.',
  },
];

export const TOOL_CHEAT_SHEETS: ToolCheatSheet[] = [
  {
    tool: 'SDIO / SDI Classic',
    folder: 'Drivers\\SDIO или Drivers\\SDI',
    purpose: 'Автономная установка драйверов для любого ПК и ноутбука без интернета',
    howToUse: 'Запустите SDIO_x64*.exe, при первом запуске примите лицензию, отметьте «Для этого ПК» и нажмите «Установить».',
  },
  {
    tool: 'Office 2021 / 2024 LTSC',
    folder: 'Installers\\Office 2021 / 2024',
    purpose: 'Полный офлайн-установщик Microsoft Office (Word, Excel, PowerPoint, Outlook, ru-ru)',
    howToUse: 'Запустите файл Установить_Офлайн.cmd — внутри уже скачан полный кэш Office\\Data через официальный ODT.',
  },
  {
    tool: 'CrystalDiskInfo + Victoria',
    folder: 'Portable\\Диагностика',
    purpose: 'Проверка здоровья SSD/HDD (SMART), температуры и битых секторов',
    howToUse: 'Сначала посмотрите SMART в CrystalDiskInfo, при подозрении на задержки сделайте Read/Verify-тест в Victoria.',
  },
  {
    tool: 'HWiNFO + OCCT + FurMark',
    folder: 'Portable\\Диагностика',
    purpose: 'Контроль температур, напряжений БП и стресс-тест CPU/GPU',
    howToUse: 'Запускайте HWiNFO в режиме «Только датчики» параллельно с тестами OCCT или FurMark.',
  },
  {
    tool: 'DDU (Display Driver Uninstaller)',
    folder: 'Portable\\Утилиты',
    purpose: 'Полная зачистка драйверов видеокарты и звука',
    howToUse: 'Обязательно запускайте в Безопасном режиме Windows перед установкой нового драйвера при чёрных экранах.',
  },
  {
    tool: 'ProduKey + WirelessKeyView',
    folder: 'Portable\\Утилиты',
    purpose: 'Извлечение ключей Windows/BIOS и сохранённых паролей Wi-Fi',
    howToUse: 'Выгружайте перед переустановкой ОС. Пароль на архив WirelessKeyView: WKey4567# (защита от ложного срабатывания АВ).',
  },
  {
    tool: 'KVRT + CureIt + AdwCleaner',
    folder: 'Portable\\Антивирусы',
    purpose: 'Тройной антивирусный и рекламный сканер без установки в систему',
    howToUse: 'Запускайте по очереди; AdwCleaner перезагрузит ПК после удаления рекламных расширений и задач.',
  },
  {
    tool: 'Sergei Strelec WinPE / HBCD',
    folder: 'ISO\\WinPE',
    purpose: 'Аварийная загрузка, когда основная Windows не стартует',
    howToUse: 'Выберите образ в меню загрузки Ventoy (F12/F8 при старте ПК).',
  },
];

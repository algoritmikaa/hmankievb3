<!DOCTYPE html>
<html lang="ru">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
    <title>Защита Дома: Оборона АК-47</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <link href="https://fonts.googleapis.com/css2?family=Russo+One&family=Inter:wght@400;600;700;800&display=swap" rel="stylesheet">
    <style>
        * {
            box-sizing: border-box;
            user-select: none;
            -webkit-user-select: none;
        }
        body {
            margin: 0;
            padding: 0;
            background-color: #0f172a;
            color: #f8fafc;
            font-family: 'Inter', sans-serif;
            overflow: hidden;
            height: 100vh;
            display: flex;
            flex-direction: column;
        }
        .font-display {
            font-family: 'Russo One', sans-serif;
        }
        #game-wrapper {
            position: relative;
            flex: 1;
            width: 100%;
            min-height: 240px;
            overflow: hidden;
            cursor: crosshair;
        }
        canvas {
            display: block;
            width: 100%;
            height: 100%;
        }
        /* Стили кнопок прокачки */
        .upgrade-btn {
            transition: all 0.15s ease;
            position: relative;
            overflow: hidden;
        }
        .upgrade-btn:not(:disabled):hover {
            transform: translateY(-2px);
            box-shadow: 0 6px 15px rgba(0, 0, 0, 0.4);
        }
        .upgrade-btn:not(:disabled):active {
            transform: translateY(1px);
        }
        .upgrade-btn:disabled {
            opacity: 0.48;
            cursor: not-allowed;
            filter: grayscale(40%);
        }
        /* Анимация пульсации для кнопки следующей волны */
        @keyframes pulseGlow {
            0%, 100% { box-shadow: 0 0 12px rgba(234, 179, 8, 0.45); }
            50% { box-shadow: 0 0 24px rgba(234, 179, 8, 0.95); }
        }
        .wave-ready-btn {
            animation: pulseGlow 1.6s infinite;
        }
        /* Кастомный скроллбар для мобильных устройств */
        ::-webkit-scrollbar {
            width: 6px;
            height: 6px;
        }
        ::-webkit-scrollbar-track {
            background: #1e293b;
        }
        ::-webkit-scrollbar-thumb {
            background: #475569;
            border-radius: 3px;
        }
    </style>
</head>
<body>

    <!-- ВЕРХНЯЯ ПАНЕЛЬ СТАТУСА (HUD) -->
    <header class="bg-slate-900/95 border-b border-slate-700/80 px-3 py-2 sm:px-5 sm:py-2.5 flex flex-wrap items-center justify-between gap-2 z-20 shadow-lg">
        <!-- Левая часть: Прочность Дома -->
        <div class="flex items-center gap-3 min-w-[190px] sm:min-w-[240px]">
            <div class="bg-slate-800 p-2 rounded-lg border border-slate-700 flex items-center justify-center text-emerald-400">
                <svg class="w-6 h-6" fill="none" stroke="currentColor" stroke-width="2" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6"/>
                </svg>
            </div>
            <div class="flex-1">
                <div class="flex justify-between items-center text-xs sm:text-sm font-bold mb-1">
                    <span class="text-slate-300">ДОМ (Ур. <span id="hud-house-lvl" class="text-emerald-400">1</span>)</span>
                    <span id="hud-hp-text" class="text-white">500 / 500</span>
                </div>
                <div class="w-full h-3.5 bg-slate-800 rounded-full overflow-hidden border border-slate-700 p-0.5">
                    <div id="hud-hp-bar" class="h-full bg-gradient-to-r from-emerald-500 to-green-400 rounded-full transition-all duration-200" style="width: 100%;"></div>
                </div>
            </div>
        </div>

        <!-- Центр: Волна и управление пропуском волн -->
        <div class="flex flex-wrap items-center gap-1.5 sm:gap-2.5">
            <div class="bg-slate-800/90 border border-slate-700 px-3 py-1 rounded-xl text-center">
                <div class="text-[10px] uppercase tracking-wider text-slate-400 font-semibold">Волна</div>
                <div class="font-display text-base sm:text-xl text-amber-400 leading-tight">
                    <span id="hud-wave">1</span> <span class="text-slate-500 text-sm">/ 20</span>
                </div>
            </div>

            <div class="bg-slate-800/90 border border-slate-700 px-3 py-1 rounded-xl text-center">
                <div class="text-[10px] uppercase tracking-wider text-slate-400 font-semibold">Зомби</div>
                <div id="hud-enemies" class="font-display text-base sm:text-xl text-rose-400 leading-tight">0</div>
            </div>

            <!-- Кнопка старта волны (когда пауза между волнами) -->
            <button id="btn-next-wave" class="bg-gradient-to-r from-amber-500 to-orange-600 hover:from-amber-400 hover:to-orange-500 text-slate-950 font-extrabold text-xs sm:text-sm px-3 py-2 sm:px-4 rounded-xl shadow-md transition active:scale-95 flex items-center gap-1.5">
                <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 20 20"><path d="M4.555 5.168A1 1 0 003 6v8a1 1 0 001.555.832L10 11.202V14a1 1 0 001.555.832l6-4a1 1 0 000-1.664l-6-4A1 1 0 0010 6v2.798l-5.445-3.63z"/></svg>
                <span id="btn-wave-text">Начать волну 1</span>
            </button>

            <!-- Единая кнопка скипа волны с 10-секундным таймером и прогресс-баром -->
            <button id="btn-skip-wave" class="hidden relative overflow-hidden bg-slate-800 border border-slate-600 text-slate-400 disabled:cursor-not-allowed font-extrabold text-xs sm:text-sm px-3 py-2 sm:px-4 rounded-xl shadow-lg transition active:scale-95 flex items-center gap-1.5" title="Призвать следующую волну поверх текущих зомби [N / Пробел]">
                <div id="btn-skip-wave-progress" class="absolute inset-y-0 left-0 bg-amber-500/20 pointer-events-none transition-all duration-100" style="width: 0%;"></div>
                <span id="btn-skip-wave-label" class="relative z-10">ЖДИТЕ 10с...</span>
                <span id="btn-skip-wave-badge" class="relative z-10 hidden bg-black/35 px-1.5 py-0.5 rounded text-amber-100 font-black">[N] &gt;&gt;</span>
            </button>
        </div>

        <!-- Правая часть: Монеты, Убийства, Звук -->
        <div class="flex items-center gap-2 sm:gap-3">
            <div class="bg-slate-800/90 border border-amber-500/30 px-3 py-1 rounded-xl flex items-center gap-2">
                <div class="w-5 h-5 rounded-full bg-amber-400 text-slate-950 font-black flex items-center justify-center text-xs shadow-inner">$</div>
                <div>
                    <div class="text-[10px] uppercase text-slate-400 font-semibold leading-none">Монеты</div>
                    <div id="hud-money" class="font-display text-base sm:text-lg text-amber-300 leading-tight">120</div>
                </div>
            </div>

            <div class="bg-slate-800/90 border border-slate-700 px-3 py-1 rounded-xl hidden sm:block">
                <div class="text-[10px] uppercase text-slate-400 font-semibold leading-none">Убито</div>
                <div id="hud-kills" class="font-display text-base sm:text-lg text-slate-200 leading-tight">0</div>
            </div>

            <button id="btn-sound" class="bg-slate-800 hover:bg-slate-700 border border-slate-700 p-2 rounded-xl text-slate-300 transition" title="Вкл/Выкл звук">
                <svg id="icon-sound-on" class="w-5 h-5" fill="none" stroke="currentColor" stroke-width="2" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" d="M15.536 8.464a5 5 0 010 7.072m2.828-9.9a9 9 0 010 12.728M5.586 15H4a1 1 0 01-1-1v-4a1 1 0 011-1h1.586l4.707-4.707C10.923 3.663 12 4.109 12 5v14c0 .891-1.077 1.337-1.707.707L5.586 15z"/>
                </svg>
                <svg id="icon-sound-off" class="w-5 h-5 hidden text-rose-400" fill="none" stroke="currentColor" stroke-width="2" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" d="M5.586 15H4a1 1 0 01-1-1v-4a1 1 0 011-1h1.586l4.707-4.707C10.923 3.663 12 4.109 12 5v14c0 .891-1.077 1.337-1.707.707L5.586 15zM17 14l2-2m0 0l2-2m-2 2l-2-2m2 2l2 2"/>
                </svg>
            </button>
        </div>
    </header>

    <!-- ИГРОВОЕ ПОЛЕ (CANVAS) -->
    <main id="game-wrapper">
        <canvas id="gameCanvas"></canvas>

        <!-- Полоска здоровья Главного Зомби-Босса (20 волна) -->
        <div id="boss-hud" class="hidden pointer-events-none absolute top-3 left-1/2 -translate-x-1/2 w-[90vw] max-w-xl bg-slate-950/90 border-2 border-rose-500/70 px-4 py-2 rounded-2xl shadow-2xl z-10">
            <div class="flex justify-between items-center text-xs sm:text-sm font-display mb-1">
                <span class="text-rose-400 tracking-wider">💀 ГЛАВНЫЙ ЗОМБИ-БОСС</span>
                <span id="boss-hud-hp" class="text-white">4500 / 4500</span>
            </div>
            <div class="w-full h-3.5 bg-slate-900 rounded-full overflow-hidden border border-rose-900/80 p-0.5">
                <div id="boss-hud-bar" class="h-full bg-gradient-to-r from-rose-600 via-red-500 to-orange-500 rounded-full transition-all duration-150" style="width: 100%;"></div>
            </div>
        </div>

        <!-- Баннер объявления волны / пропуска -->
        <div id="wave-banner" class="pointer-events-none absolute top-16 left-1/2 -translate-x-1/2 bg-slate-900/90 border border-amber-500/50 px-5 py-2 rounded-2xl shadow-2xl opacity-0 transition-opacity duration-300 text-center z-10 max-w-[92vw]">
            <div id="wave-banner-title" class="font-display text-lg sm:text-2xl text-amber-400 tracking-wide">ВОЛНА 1</div>
            <div id="wave-banner-sub" class="text-xs sm:text-sm text-slate-300 font-medium">Приготовьтесь к обороне!</div>
        </div>
        <!-- Плавающая кнопка скипа волны прямо на игровом экране (с 10-секундным кулдауном) -->
        <button id="canvas-skip-btn" class="hidden absolute bottom-3 right-3 overflow-hidden bg-slate-900/90 border-2 border-slate-600 text-slate-400 disabled:cursor-not-allowed font-extrabold text-xs sm:text-sm px-4 py-2.5 rounded-2xl shadow-xl transition active:scale-95 flex items-center gap-2 z-10">
            <div id="canvas-skip-progress" class="absolute inset-y-0 left-0 bg-amber-500/20 pointer-events-none transition-all duration-100" style="width: 0%;"></div>
            <span id="canvas-skip-label" class="relative z-10">ЖДИТЕ 10с...</span>
            <span id="canvas-skip-badge" class="relative z-10 hidden bg-black/35 px-1.5 py-0.5 rounded text-xs text-amber-100">[N] &gt;&gt;</span>
        </button>

        <!-- Подсказка управления -->
        <div class="pointer-events-none absolute bottom-2.5 left-3 bg-slate-950/65 backdrop-blur-sm border border-slate-700/60 px-3 py-1 rounded-lg text-[11px] sm:text-xs text-slate-300">
            🎯 Наводите и зажимайте <span class="text-amber-400 font-bold">ЛКМ / Палец</span> для стрельбы из АК-47 • <span class="text-orange-300 font-bold">[N]</span> — скип волны (раз в 10 сек.)
        </div>

        <!-- Стартовый экран / Экран Победы / Поражения -->
        <div id="modal-overlay" class="absolute inset-0 bg-slate-950/85 backdrop-blur-md flex items-center justify-center p-4 z-30">
            <div class="bg-slate-900 border border-slate-700 rounded-3xl max-w-lg w-full p-6 sm:p-8 text-center shadow-2xl">
                <div id="modal-badge" class="inline-block bg-amber-500/20 text-amber-400 border border-amber-500/40 px-3 py-1 rounded-full text-xs font-bold uppercase tracking-wider mb-3">
                    Оборона Базы • 20 Волн
                </div>
                <h1 id="modal-title" class="font-display text-2xl sm:text-4xl text-white mb-3 tracking-wide">
                    ЗАЩИТА ДОМА: АК-47
                </h1>
                <p id="modal-desc" class="text-slate-300 text-sm sm:text-base mb-6 leading-relaxed">
                    Сдержите 20 волн зомби! Стреляйте из <span class="text-amber-400 font-semibold">АК-47</span>, укрепляйте <span class="text-emerald-400 font-semibold">Дом</span> и ставьте до <span class="text-sky-400 font-semibold">3 турелей</span>. Кнопка <span class="text-purple-400 font-semibold">«Пропустить волну &gt;&gt;»</span> запускает следующую волну досрочно поверх оставшихся врагов!
                </p>

                <!-- Легенда врагов -->
                <div id="modal-enemies-info" class="grid grid-cols-2 sm:grid-cols-3 gap-2 text-left bg-slate-800/70 p-3.5 rounded-2xl border border-slate-700/70 mb-6 text-xs">
                    <div class="flex items-center gap-2"><span class="w-3 h-3 rounded-full bg-lime-500 inline-block"></span><span>Обычный зомби</span></div>
                    <div class="flex items-center gap-2"><span class="w-3 h-3 rounded-full bg-cyan-400 inline-block"></span><span>Быстрый бегун</span></div>
                    <div class="flex items-center gap-2"><span class="w-3 h-3 rounded-full bg-slate-400 inline-block"></span><span>Зомби-волк</span></div>
                    <div class="flex items-center gap-2"><span class="w-3 h-3 rounded-full bg-orange-500 inline-block"></span><span>Мини-босс</span></div>
                    <div class="flex items-center gap-2 col-span-2"><span class="w-3 h-3 rounded-full bg-rose-600 inline-block"></span><span class="text-rose-300 font-semibold">Главный Босс (20 волна)</span></div>
                </div>

                <button id="btn-start-game" class="w-full bg-gradient-to-r from-emerald-500 to-teal-600 hover:from-emerald-400 hover:to-teal-500 text-slate-950 font-display text-lg sm:text-xl py-3.5 rounded-2xl shadow-lg shadow-emerald-950/50 transition active:scale-95">
                    В БОЙ!
                </button>
            </div>
        </div>
    </main>

    <!-- НИЖНЯЯ ПАНЕЛЬ: 3 ВЕТКИ ПРОКАЧКИ -->
    <section class="bg-slate-900 border-t border-slate-700/90 p-2.5 sm:p-3.5 z-20 max-h-[42vh] overflow-y-auto">
        <div class="max-w-7xl mx-auto grid grid-cols-1 md:grid-cols-3 gap-2.5 sm:gap-3.5">

            <!-- 1. ВЕТКА: ПРОКАЧКА ДОМА -->
            <div class="bg-slate-800/85 border border-emerald-500/30 rounded-2xl p-3 flex flex-col justify-between">
                <div class="flex items-center justify-between mb-2">
                    <div class="flex items-center gap-2">
                        <span class="bg-emerald-500/20 text-emerald-400 p-1.5 rounded-lg">
                            <svg class="w-4 h-4" fill="none" stroke="currentColor" stroke-width="2.2" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" d="M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6"/></svg>
                        </span>
                        <h2 class="font-display text-sm sm:text-base text-emerald-300 tracking-wide">1. УЛУЧШЕНИЕ ДОМА</h2>
                    </div>
                    <span class="text-xs font-bold text-slate-400">Макс. HP: <span id="stat-house-maxhp" class="text-emerald-400">500</span></span>
                </div>

                <div class="grid grid-cols-2 gap-2">
                    <button id="btn-upg-house" class="upgrade-btn bg-emerald-600/25 hover:bg-emerald-600/40 border border-emerald-500/50 rounded-xl p-2 text-left flex flex-col justify-between">
                        <div class="text-xs font-bold text-emerald-200">Укрепить стены</div>
                        <div class="text-[11px] text-emerald-300/80">+250 Макс. HP</div>
                        <div class="mt-1.5 flex items-center justify-between">
                            <span class="text-[10px] bg-slate-900/80 px-1.5 py-0.5 rounded text-slate-300">Ур. <span id="lvl-house">1</span></span>
                            <span class="font-display text-xs sm:text-sm text-amber-300">$<span id="cost-house">80</span></span>
                        </div>
                    </button>

                    <button id="btn-repair-house" class="upgrade-btn bg-teal-600/25 hover:bg-teal-600/40 border border-teal-500/50 rounded-xl p-2 text-left flex flex-col justify-between">
                        <div class="text-xs font-bold text-teal-200">Ремонт дома</div>
                        <div class="text-[11px] text-teal-300/80">Восст. +200 HP</div>
                        <div class="mt-1.5 flex items-center justify-between">
                            <span id="repair-status" class="text-[10px] bg-slate-900/80 px-1.5 py-0.5 rounded text-slate-300">Целый</span>
                            <span class="font-display text-xs sm:text-sm text-amber-300">$<span id="cost-repair">40</span></span>
                        </div>
                    </button>
                </div>
            </div>

            <!-- 2. ВЕТКА: ПРОКАЧКА ЗАЩИТЫ (ТУРЕЛИ МАКС. 3) -->
            <div class="bg-slate-800/85 border border-sky-500/30 rounded-2xl p-3 flex flex-col justify-between">
                <div class="flex items-center justify-between mb-2">
                    <div class="flex items-center gap-2">
                        <span class="bg-sky-500/20 text-sky-400 p-1.5 rounded-lg">
                            <svg class="w-4 h-4" fill="none" stroke="currentColor" stroke-width="2.2" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"/></svg>
                        </span>
                        <h2 class="font-display text-sm sm:text-base text-sky-300 tracking-wide">2. ЗАЩИТА (ТУРЕЛИ)</h2>
                    </div>
                    <span class="text-xs font-bold text-slate-400">Поставлено: <span id="stat-turret-count" class="text-sky-400">0 / 3</span></span>
                </div>

                <div class="grid grid-cols-3 gap-1.5">
                    <button id="btn-buy-turret" class="upgrade-btn bg-sky-600/30 hover:bg-sky-600/45 border border-sky-400/60 rounded-xl p-2 text-left flex flex-col justify-between">
                        <div class="text-[11px] font-bold text-sky-100 leading-tight">+ Турель</div>
                        <div class="text-[10px] text-sky-300/80">Авто-огонь</div>
                        <div class="mt-1.5 flex items-center justify-between">
                            <span class="text-[10px] bg-slate-900/80 px-1 py-0.5 rounded text-slate-300"><span id="lvl-turret-count">0</span>/3</span>
                            <span id="cost-turret-wrap" class="font-display text-xs text-amber-300">$<span id="cost-turret">150</span></span>
                        </div>
                    </button>

                    <button id="btn-upg-turret-dmg" class="upgrade-btn bg-indigo-600/25 hover:bg-indigo-600/40 border border-indigo-400/50 rounded-xl p-2 text-left flex flex-col justify-between">
                        <div class="text-[11px] font-bold text-indigo-200 leading-tight">Урон турели</div>
                        <div class="text-[10px] text-indigo-300/80">Урон: <span id="stat-turret-dmg">14</span></div>
                        <div class="mt-1.5 flex items-center justify-between">
                            <span class="text-[10px] bg-slate-900/80 px-1 py-0.5 rounded text-slate-300">Ур.<span id="lvl-turret-dmg">1</span></span>
                            <span class="font-display text-xs text-amber-300">$<span id="cost-turret-dmg">110</span></span>
                        </div>
                    </button>

                    <button id="btn-upg-turret-spd" class="upgrade-btn bg-cyan-600/25 hover:bg-cyan-600/40 border border-cyan-400/50 rounded-xl p-2 text-left flex flex-col justify-between">
                        <div class="text-[11px] font-bold text-cyan-200 leading-tight">Скорость турели</div>
                        <div class="text-[10px] text-cyan-300/80"><span id="stat-turret-spd">1.4</span> в/с</div>
                        <div class="mt-1.5 flex items-center justify-between">
                            <span class="text-[10px] bg-slate-900/80 px-1 py-0.5 rounded text-slate-300">Ур.<span id="lvl-turret-spd">1</span></span>
                            <span class="font-display text-xs text-amber-300">$<span id="cost-turret-spd">120</span></span>
                        </div>
                    </button>
                </div>
            </div>

            <!-- 3. ВЕТКА: ПРОКАЧКА ОРУЖИЯ (АК-47) -->
            <div class="bg-slate-800/85 border border-amber-500/30 rounded-2xl p-3 flex flex-col justify-between">
                <div class="flex items-center justify-between mb-2">
                    <div class="flex items-center gap-2">
                        <span class="bg-amber-500/20 text-amber-400 p-1.5 rounded-lg">
                            <svg class="w-4 h-4" fill="none" stroke="currentColor" stroke-width="2.2" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" d="M13 10V3L4 14h7v7l9-11h-7z"/></svg>
                        </span>
                        <h2 class="font-display text-sm sm:text-base text-amber-300 tracking-wide">3. ОРУЖИЕ: АК-47</h2>
                    </div>
                    <span class="text-xs font-bold text-slate-400">DPS: <span id="stat-ak-dps" class="text-amber-400">100</span></span>
                </div>

                <div class="grid grid-cols-2 gap-2">
                    <button id="btn-upg-ak-dmg" class="upgrade-btn bg-amber-600/25 hover:bg-amber-600/40 border border-amber-500/50 rounded-xl p-2 text-left flex flex-col justify-between">
                        <div class="text-xs font-bold text-amber-200">Урон АК-47</div>
                        <div class="text-[11px] text-amber-300/80">Урон: <span id="stat-ak-dmg">25</span> ед.</div>
                        <div class="mt-1.5 flex items-center justify-between">
                            <span class="text-[10px] bg-slate-900/80 px-1.5 py-0.5 rounded text-slate-300">Ур. <span id="lvl-ak-dmg">1</span></span>
                            <span class="font-display text-xs sm:text-sm text-amber-300">$<span id="cost-ak-dmg">70</span></span>
                        </div>
                    </button>

                    <button id="btn-upg-ak-spd" class="upgrade-btn bg-orange-600/25 hover:bg-orange-600/40 border border-orange-500/50 rounded-xl p-2 text-left flex flex-col justify-between">
                        <div class="text-xs font-bold text-orange-200">Скорострельность</div>
                        <div class="text-[11px] text-orange-300/80"><span id="stat-ak-spd">4.0</span> выстр/с</div>
                        <div class="mt-1.5 flex items-center justify-between">
                            <span class="text-[10px] bg-slate-900/80 px-1.5 py-0.5 rounded text-slate-300">Ур. <span id="lvl-ak-spd">1</span></span>
                            <span class="font-display text-xs sm:text-sm text-amber-300">$<span id="cost-ak-spd">85</span></span>
                        </div>
                    </button>
                </div>
            </div>

        </div>
    </section>

    <script>
        /**
         * ============================================================================
         * ЗВУКОВОЙ СИНТЕЗАТОР (Web Audio API - без внешних файлов)
         * ============================================================================
         */
        class SoundFX {
            constructor() {
                this.ctx = null;
                this.enabled = true;
            }

            init() {
                if (!this.ctx) {
                    const AudioCtx = window.AudioContext || window.webkitAudioContext;
                    if (AudioCtx) {
                        this.ctx = new AudioCtx();
                    }
                }
                if (this.ctx && this.ctx.state === 'suspended') {
                    this.ctx.resume();
                }
            }

            playAK47() {
                if (!this.enabled || !this.ctx) return;
                const now = this.ctx.currentTime;

                const osc = this.ctx.createOscillator();
                const gain = this.ctx.createGain();
                osc.type = 'sawtooth';
                osc.frequency.setValueAtTime(190 + Math.random() * 35, now);
                osc.frequency.exponentialRampToValueAtTime(42, now + 0.08);

                gain.gain.setValueAtTime(0.18, now);
                gain.gain.exponentialRampToValueAtTime(0.001, now + 0.085);

                osc.connect(gain);
                gain.connect(this.ctx.destination);
                osc.start(now);
                osc.stop(now + 0.09);

                const bufferSize = this.ctx.sampleRate * 0.06;
                const buffer = this.ctx.createBuffer(1, bufferSize, this.ctx.sampleRate);
                const data = buffer.getChannelData(0);
                for (let i = 0; i < bufferSize; i++) {
                    data[i] = (Math.random() * 2 - 1) * Math.exp(-i / (bufferSize * 0.35));
                }
                const noise = this.ctx.createBufferSource();
                noise.buffer = buffer;

                const filter = this.ctx.createBiquadFilter();
                filter.type = 'bandpass';
                filter.frequency.value = 1200;

                const nGain = this.ctx.createGain();
                nGain.gain.setValueAtTime(0.22, now);
                nGain.gain.exponentialRampToValueAtTime(0.01, now + 0.06);

                noise.connect(filter);
                filter.connect(nGain);
                nGain.connect(this.ctx.destination);
                noise.start(now);
            }

            playTurret() {
                if (!this.enabled || !this.ctx) return;
                const now = this.ctx.currentTime;
                const osc = this.ctx.createOscillator();
                const gain = this.ctx.createGain();
                osc.type = 'triangle';
                osc.frequency.setValueAtTime(520, now);
                osc.frequency.exponentialRampToValueAtTime(140, now + 0.06);
                gain.gain.setValueAtTime(0.09, now);
                gain.gain.exponentialRampToValueAtTime(0.001, now + 0.065);
                osc.connect(gain);
                gain.connect(this.ctx.destination);
                osc.start(now);
                osc.stop(now + 0.07);
            }

            playUpgrade() {
                if (!this.enabled || !this.ctx) return;
                const now = this.ctx.currentTime;
                [440, 554.37, 659.25].forEach((freq, i) => {
                    const osc = this.ctx.createOscillator();
                    const gain = this.ctx.createGain();
                    osc.type = 'sine';
                    osc.frequency.setValueAtTime(freq, now + i * 0.05);
                    gain.gain.setValueAtTime(0.12, now + i * 0.05);
                    gain.gain.exponentialRampToValueAtTime(0.001, now + i * 0.05 + 0.14);
                    osc.connect(gain);
                    gain.connect(this.ctx.destination);
                    osc.start(now + i * 0.05);
                    osc.stop(now + i * 0.05 + 0.15);
                });
            }

            playSkipWave() {
                if (!this.enabled || !this.ctx) return;
                const now = this.ctx.currentTime;
                [330, 440, 587.33, 880].forEach((freq, i) => {
                    const osc = this.ctx.createOscillator();
                    const gain = this.ctx.createGain();
                    osc.type = 'triangle';
                    osc.frequency.setValueAtTime(freq, now + i * 0.045);
                    gain.gain.setValueAtTime(0.14, now + i * 0.045);
                    gain.gain.exponentialRampToValueAtTime(0.001, now + i * 0.045 + 0.18);
                    osc.connect(gain);
                    gain.connect(this.ctx.destination);
                    osc.start(now + i * 0.045);
                    osc.stop(now + i * 0.045 + 0.19);
                });
            }

            playZombieDie(isBoss = false) {
                if (!this.enabled || !this.ctx) return;
                const now = this.ctx.currentTime;
                const osc = this.ctx.createOscillator();
                const gain = this.ctx.createGain();
                osc.type = 'sawtooth';
                osc.frequency.setValueAtTime(isBoss ? 110 : 150, now);
                osc.frequency.linearRampToValueAtTime(35, now + (isBoss ? 0.35 : 0.12));
                gain.gain.setValueAtTime(isBoss ? 0.25 : 0.08, now);
                gain.gain.exponentialRampToValueAtTime(0.001, now + (isBoss ? 0.36 : 0.13));
                osc.connect(gain);
                gain.connect(this.ctx.destination);
                osc.start(now);
                osc.stop(now + (isBoss ? 0.37 : 0.14));
            }

            playHouseHit() {
                if (!this.enabled || !this.ctx) return;
                const now = this.ctx.currentTime;
                const osc = this.ctx.createOscillator();
                const gain = this.ctx.createGain();
                osc.type = 'square';
                osc.frequency.setValueAtTime(95, now);
                osc.frequency.exponentialRampToValueAtTime(35, now + 0.12);
                gain.gain.setValueAtTime(0.12, now);
                gain.gain.exponentialRampToValueAtTime(0.001, now + 0.13);
                osc.connect(gain);
                gain.connect(this.ctx.destination);
                osc.start(now);
                osc.stop(now + 0.14);
            }
        }

        const sfx = new SoundFX();

        /**
         * ============================================================================
         * КОНФИГУРАЦИЯ ТИПОВ ЗОМБИ И ВОЛН (1 - 20)
         * ============================================================================
         */
        const ZOMBIE_TYPES = {
            normal: {
                name: 'Обычный зомби',
                hp: 55,
                speed: 44,
                damage: 14,
                reward: 14,
                radius: 17,
                color: '#65a30d',
                headColor: '#84cc16',
                attackRate: 1.0
            },
            fast: {
                name: 'Быстрый зомби',
                hp: 36,
                speed: 96,
                damage: 10,
                reward: 18,
                radius: 14,
                color: '#0891b2',
                headColor: '#22d3ee',
                attackRate: 0.75
            },
            wolf: {
                name: 'Зомби-волк',
                hp: 52,
                speed: 132,
                damage: 16,
                reward: 24,
                radius: 15,
                color: '#475569',
                headColor: '#94a3b8',
                attackRate: 0.65,
                isWolf: true
            },
            miniboss: {
                name: 'Зомби Мини-Босс',
                hp: 460,
                speed: 32,
                damage: 45,
                reward: 110,
                radius: 28,
                color: '#c2410c',
                headColor: '#f97316',
                attackRate: 1.35,
                isMiniBoss: true
            },
            boss: {
                name: 'ГЛАВНЫЙ ЗОМБИ-БОСС',
                hp: 4500,
                speed: 25,
                damage: 120,
                reward: 1000,
                radius: 46,
                color: '#9f1239',
                headColor: '#f43f5e',
                attackRate: 1.5,
                isBoss: true
            }
        };

        /**
         * Генератор состава волны от 1 до 20
         */
        function buildWaveQueue(waveNum) {
            const queue = [];
            const hpScale = 1 + (waveNum - 1) * 0.13;

            const addEnemies = (type, count) => {
                for (let i = 0; i < count; i++) {
                    queue.push({ type, hpScale });
                }
            };

            if (waveNum === 1) {
                addEnemies('normal', 6);
            } else if (waveNum === 2) {
                addEnemies('normal', 8);
                addEnemies('fast', 2);
            } else if (waveNum === 3) {
                addEnemies('normal', 8);
                addEnemies('fast', 5);
            } else if (waveNum === 4) {
                addEnemies('normal', 7);
                addEnemies('wolf', 5);
            } else if (waveNum === 5) {
                addEnemies('normal', 8);
                addEnemies('fast', 5);
                addEnemies('miniboss', 1);
            } else if (waveNum < 10) {
                addEnemies('normal', 8 + waveNum);
                addEnemies('fast', 4 + Math.floor(waveNum * 0.8));
                addEnemies('wolf', 3 + Math.floor(waveNum * 0.6));
                if (waveNum === 8) addEnemies('miniboss', 1);
            } else if (waveNum === 10) {
                addEnemies('normal', 12);
                addEnemies('wolf', 8);
                addEnemies('miniboss', 2);
            } else if (waveNum < 15) {
                addEnemies('normal', 10 + waveNum);
                addEnemies('fast', 8 + Math.floor(waveNum * 0.7));
                addEnemies('wolf', 6 + Math.floor(waveNum * 0.6));
                if (waveNum % 2 === 1) addEnemies('miniboss', 1);
            } else if (waveNum === 15) {
                addEnemies('fast', 14);
                addEnemies('wolf', 10);
                addEnemies('miniboss', 3);
            } else if (waveNum < 20) {
                addEnemies('normal', 14 + waveNum);
                addEnemies('fast', 12 + waveNum);
                addEnemies('wolf', 10 + Math.floor(waveNum * 0.7));
                addEnemies('miniboss', 2);
            } else if (waveNum === 20) {
                addEnemies('normal', 16);
                addEnemies('fast', 14);
                addEnemies('wolf', 12);
                addEnemies('miniboss', 3);
                addEnemies('boss', 1);
            }

            // Перемешиваем очередь, но оставляем боссов ближе к концу волны
            const regulars = queue.filter(e => e.type !== 'boss' && e.type !== 'miniboss');
            const bosses = queue.filter(e => e.type === 'boss' || e.type === 'miniboss');
            for (let i = regulars.length - 1; i > 0; i--) {
                const j = Math.floor(Math.random() * (i + 1));
                [regulars[i], regulars[j]] = [regulars[j], regulars[i]];
            }
            return [...regulars, ...bosses];
        }

        /**
         * ============================================================================
         * СОСТОЯНИЕ ИГРЫ
         * ============================================================================
         */
        const canvas = document.getElementById('gameCanvas');
        const ctx = canvas.getContext('2d');
        const gameWrapper = document.getElementById('game-wrapper');

        const state = {
            running: false,
            gameOver: false,
            victory: false,
            wave: 1,
            maxWaves: 20,
            waveActive: false,
            spawnQueue: [],
            spawnTimer: 0,
            spawnInterval: 1.15,
            skipCooldown: 0,
            skipCooldownMax: 10.0,
            lastDisplayedSkipSec: -1,

            money: 120,
            kills: 0,

            // 1. Дом
            house: {
                level: 1,
                hp: 500,
                maxHp: 500,
                upgradeCost: 80,
                repairCost: 40,
                hitFlash: 0
            },

            // 2. Турели (максимум 3)
            turrets: {
                count: 0,
                maxCount: 3,
                buyCost: 150,
                dmgLevel: 1,
                damage: 14,
                dmgCost: 110,
                spdLevel: 1,
                fireRate: 1.4,
                spdCost: 120,
                instances: []
            },

            // 3. Оружие игрока АК-47
            ak47: {
                dmgLevel: 1,
                damage: 25,
                dmgCost: 70,
                spdLevel: 1,
                fireRate: 4.0,
                spdCost: 85,
                cooldown: 0,
                recoil: 0,
                muzzleFlash: 0,
                angle: 0
            },

            // Ввод мыши / тача
            pointer: {
                x: 500,
                y: 250,
                isDown: false
            },

            // Игровые сущности
            enemies: [],
            bullets: [],
            particles: [],
            floatingTexts: [],
            shells: [],
            skipWaveFlash: 0,
            screenShake: 0
        };

        /**
         * Позиции турелей относительно правой стены дома
         */
        function rebuildTurretInstances() {
            const wallX = getHouseWallX();
            const h = canvas.height;
            const slotsY = [h * 0.24, h * 0.50, h * 0.76];
            const oldAngles = state.turrets.instances.map(t => t.angle);

            state.turrets.instances = [];
            for (let i = 0; i < state.turrets.count; i++) {
                state.turrets.instances.push({
                    x: wallX + 18,
                    y: slotsY[i],
                    angle: oldAngles[i] || 0,
                    cooldown: Math.random() * 0.3,
                    recoil: 0,
                    muzzleFlash: 0
                });
            }
        }

        function getHouseWallX() {
            return Math.max(105, Math.min(180, canvas.width * 0.16));
        }

        function getPlayerPos() {
            return {
                x: getHouseWallX() - 12,
                y: canvas.height * 0.5
            };
        }

        /**
         * Адаптивный ресайз Canvas
         */
        function resizeCanvas() {
            const rect = gameWrapper.getBoundingClientRect();
            canvas.width = rect.width;
            canvas.height = rect.height;
            rebuildTurretInstances();
        }
        window.addEventListener('resize', resizeCanvas);

        /**
         * ============================================================================
         * УПРАВЛЕНИЕ ВОЛНАМИ И ПРОПУСК (СКИП) ВОЛН
         * ============================================================================
         */
        function showBanner(title, sub, isBoss = false, isSkip = false) {
            const banner = document.getElementById('wave-banner');
            const titleEl = document.getElementById('wave-banner-title');
            const subEl = document.getElementById('wave-banner-sub');

            titleEl.textContent = title;
            subEl.textContent = sub;

            if (isBoss) {
                titleEl.className = 'font-display text-lg sm:text-2xl text-rose-500 tracking-wide';
            } else if (isSkip) {
                titleEl.className = 'font-display text-lg sm:text-2xl text-purple-300 tracking-wide';
            } else {
                titleEl.className = 'font-display text-lg sm:text-2xl text-amber-400 tracking-wide';
            }

            banner.style.opacity = '1';
            clearTimeout(banner._hideTimer);
            banner._hideTimer = setTimeout(() => {
                banner.style.opacity = '0';
            }, 2600);
        }

        function startNextWave() {
            if (!state.running || state.gameOver || state.victory) return;
            if (state.waveActive) return;

            sfx.init();
            state.waveActive = true;
            state.spawnQueue = buildWaveQueue(state.wave);
            state.spawnTimer = 0.2;
            state.spawnInterval = Math.max(0.32, 1.15 - (state.wave - 1) * 0.042);
            state.skipCooldown = state.wave < state.maxWaves ? state.skipCooldownMax : 0;
            state.lastDisplayedSkipSec = -1;

            const isBossWave = state.wave === 20;
            showBanner(
                isBossWave ? `ВОЛНА 20 — ФИНАЛЬНЫЙ БОСС!` : `ВОЛНА ${state.wave} / 20`,
                isBossWave ? 'Внимание! Идёт Главный Зомби-Босс!' : 'Удерживайте оборону дома!',
                isBossWave
            );
            updateUI();
        }

        /**
         * Скип текущей волны (>>):
         * Доступен только после 10 секунд ожидания.
         * Старые враги на карте и в очереди НЕ исчезают и НЕ умирают!
         * Счётчик волн увеличивается на +1 (вплоть до 20-й), а враги новой волны
         * добавляются в очередь и начинают выходить поверх уже существующих зомби.
         */
        function skipCurrentWave() {
            if (!state.running || state.gameOver || state.victory) return;

            // Если волна ещё не запущена (пауза между волнами) — просто запускаем текущую волну
            if (!state.waveActive) {
                startNextWave();
                return;
            }

            // На 20-й финальной волне дальше скипать некуда
            if (state.wave >= state.maxWaves) {
                return;
            }

            // Проверка 10-секундной перезарядки
            if (state.skipCooldown > 0) {
                const secLeft = Math.ceil(state.skipCooldown);
                const p = getPlayerPos();
                addFloatingText(p.x + 70, p.y - 45, `Скип доступен через ${secLeft} сек.`, '#fca5a5');
                return;
            }

            sfx.init();
            sfx.playSkipWave();

            state.wave++;
            // Перезапускаем 10-секундный таймер для следующей волны
            state.skipCooldown = state.wave < state.maxWaves ? state.skipCooldownMax : 0;
            state.lastDisplayedSkipSec = -1;

            const newWaveEnemies = buildWaveQueue(state.wave);
            // Добавляем врагов следующей волны поверх оставшихся невышедших врагов
            state.spawnQueue = [...state.spawnQueue, ...newWaveEnemies];
            state.spawnInterval = Math.max(0.24, (1.15 - (state.wave - 1) * 0.042) * 0.85);
            state.spawnTimer = Math.min(state.spawnTimer, 0.25);

            // Визуальная вспышка тревоги на экране
            state.skipWaveFlash = 0.85;
            state.screenShake = 6;

            const isBossWave = state.wave === 20;
            addFloatingText(
                canvas.width * 0.5,
                canvas.height * 0.38,
                isBossWave ? 'ВОЛНА 20: БОСС ПРИЗВАН!' : `ВОЛНА ${state.wave} ПРИЗВАНА!`,
                isBossWave ? '#fb7185' : '#fb923c'
            );

            showBanner(
                isBossWave ? `ВОЛНА 20 ПРИЗВАНА — БОСС ИДЁТ!` : `ВОЛНА ${state.wave} ПРИЗВАНА!`,
                isBossWave ? 'Главный Босс вышел поверх оставшихся врагов!' : 'Враги объединяются! Оставшиеся зомби продолжают атаку!',
                isBossWave,
                true
            );
            updateUI();
        }

        function onWaveCleared() {
            state.waveActive = false;
            state.skipCooldown = 0;
            state.lastDisplayedSkipSec = -1;
            const bonus = 35 + state.wave * 12;
            state.money += bonus;
            addFloatingText(getHouseWallX() + 60, canvas.height * 0.35, `Волна пройдена! +$${bonus}`, '#fbbf24');

            if (state.wave >= state.maxWaves) {
                triggerVictory();
                return;
            }

            state.wave++;
            state.prepTimer = state.prepDuration;
            showBanner(`ВОЛНА ЗАЧИЩЕНА!`, `Бонус +$${bonus}. Подготовка к волне ${state.wave}...`);
            updateUI();
        }

        /**
         * Подсчёт награды за всю волну (используется при быстром перескоке через волны)
         */
        function calculateWaveTotalReward(waveNum) {
            const q = buildWaveQueue(waveNum);
            let sum = 0;
            for (const item of q) {
                sum += ZOMBIE_TYPES[item.type].reward;
            }
            sum += 35 + waveNum * 12; // Бонус за завершение волны
            return sum;
        }

        /**
         * Мгновенный пропуск ТЕКУЩЕЙ активной волны (>>):
         * зачищает всех врагов на поле и в очереди, выдаёт награду и переходит к следующей волне.
         */
        function skipCurrentWave() {
            if (!state.running || state.gameOver || state.victory) return;
            if (!state.waveActive) {
                // Если волна ещё не запущена — сразу запускаем её и пропускаем к следующей
                jumpWaves(1);
                return;
            }

            sfx.init();
            sfx.playSkipWave();

            let earnedReward = 0;
            let skippedKills = 0;

            // 1. Уничтожаем всех живых зомби на экране с эффектами
            for (const e of state.enemies) {
                earnedReward += e.reward;
                skippedKills++;
                spawnBlood(e.x, e.y, '#c084fc', 10);
            }
            state.enemies = [];

            // 2. Засчитываем всех зомби, которые ещё не успели выйти из очереди
            for (const item of state.spawnQueue) {
                earnedReward += ZOMBIE_TYPES[item.type].reward;
                skippedKills++;
            }
            state.spawnQueue = [];
            state.bullets = [];

            // 3. Начисляем награду за врагов + бонус за завершение волны
            const clearBonus = 35 + state.wave * 12;
            const totalGain = earnedReward + clearBonus;
            state.money += totalGain;
            state.kills += skippedKills;
            state.waveActive = false;

            // Визуальная вспышка зачистки волны
            state.skipWaveFlash = 1.0;
            state.screenShake = 8;
            addFloatingText(canvas.width * 0.5, canvas.height * 0.42, `ВОЛНА ${state.wave} ПРОПУЩЕНА! +$${totalGain}`, '#d8b4fe');

            if (state.wave >= state.maxWaves) {
                triggerVictory();
                return;
            }

            const skippedWaveNum = state.wave;
            state.wave++;
            showBanner(
                `ВОЛНА ${skippedWaveNum} ПРОПУЩЕНА >> ВОЛНА ${state.wave}`,
                `Получено +$${totalGain} за зачистку! Нажмите «Начать волну ${state.wave}»`,
                state.wave === 20,
                true
            );
            updateUI();
        }

        /**
         * Быстрый перескок на N волн вперёд (+1 волна, +5 волн) или сразу на целевую волну (например, 20 — Босс)
         */
        function jumpWaves(stepCount, exactTargetWave = null) {
            if (!state.running || state.gameOver || state.victory) return;
            sfx.init();
            sfx.playSkipWave();

            let targetWave = exactTargetWave !== null
                ? Math.min(state.maxWaves, Math.max(state.wave, exactTargetWave))
                : Math.min(state.maxWaves + 1, state.wave + stepCount);

            // Если текущая волна идёт и мы на 20-й волне нажали «Босс (20)», просто пропускаем текущую
            if (exactTargetWave === 20 && state.wave === 20) {
                if (!state.waveActive) startNextWave();
                return;
            }

            let totalReward = 0;
            let totalKills = 0;

            // Если сейчас идёт волна — зачищаем её остатки
            if (state.waveActive) {
                for (const e of state.enemies) {
                    totalReward += e.reward;
                    totalKills++;
                    spawnBlood(e.x, e.y, '#c084fc', 8);
                }
                for (const item of state.spawnQueue) {
                    totalReward += ZOMBIE_TYPES[item.type].reward;
                    totalKills++;
                }
                totalReward += 35 + state.wave * 12;
                state.enemies = [];
                state.spawnQueue = [];
                state.bullets = [];
                state.waveActive = false;
                state.wave++;
            }

            // Пропускаем промежуточные волны до targetWave
            while (state.wave < targetWave && state.wave <= state.maxWaves) {
                const q = buildWaveQueue(state.wave);
                totalKills += q.length;
                totalReward += calculateWaveTotalReward(state.wave);
                state.wave++;
            }

            state.money += totalReward;
            state.kills += totalKills;
            state.skipWaveFlash = 1.0;

            if (state.wave > state.maxWaves) {
                state.wave = state.maxWaves;
                triggerVictory();
                return;
            }

            if (totalReward > 0) {
                addFloatingText(canvas.width * 0.5, canvas.height * 0.42, `ПЕРЕХОД НА ВОЛНУ ${state.wave}! +$${totalReward}`, '#d8b4fe');
            }

            // Если игрок нажал быстрый переход к Боссу (20 волна) — сразу запускаем 20-ю волну!
            if (exactTargetWave === 20) {
                startNextWave();
            } else {
                showBanner(
                    `ПЕРЕХОД НА ВОЛНУ ${state.wave} / 20`,
                    totalReward > 0 ? `Начислено +$${totalReward} за пропущенные волны` : 'Готово к запуску!',
                    state.wave === 20,
                    true
                );
                updateUI();
            }
        }

        function onWaveCleared() {
            state.waveActive = false;
            const bonus = 35 + state.wave * 12;
            state.money += bonus;
            addFloatingText(getHouseWallX() + 60, canvas.height * 0.35, `Волна пройдена! +$${bonus}`, '#fbbf24');

            if (state.wave >= state.maxWaves) {
                triggerVictory();
                return;
            }

            state.wave++;
            showBanner(`ВОЛНА ЗАЧИЩЕНА!`, `Бонус +$${bonus}. Прокачайте базу и начните волну ${state.wave}`);
            updateUI();
        }

        function triggerVictory() {
            state.victory = true;
            state.running = false;
            const overlay = document.getElementById('modal-overlay');
            document.getElementById('modal-badge').textContent = 'ПОБЕДА! ВСЕ 20 ВОЛН ПРОЙДЕНЫ';
            document.getElementById('modal-badge').className = 'inline-block bg-emerald-500/20 text-emerald-400 border border-emerald-500/40 px-3 py-1 rounded-full text-xs font-bold uppercase tracking-wider mb-3';
            document.getElementById('modal-title').textContent = 'ДОМ СПАСЁН!';
            document.getElementById('modal-desc').innerHTML = `Вы уничтожили <span class="text-rose-400 font-bold">Главного Зомби-Босса</span> и защитили свой дом!<br>Всего уничтожено врагов: <span class="text-amber-400 font-bold">${state.kills}</span>.`;
            document.getElementById('modal-enemies-info').classList.add('hidden');
            document.getElementById('btn-start-game').textContent = 'ИГРАТЬ СНОВА';
            overlay.classList.remove('hidden');
            updateUI();
        }

        function triggerGameOver() {
            state.gameOver = true;
            state.running = false;
            const overlay = document.getElementById('modal-overlay');
            document.getElementById('modal-badge').textContent = `ПОРАЖЕНИЕ НА ВОЛНЕ ${state.wave}`;
            document.getElementById('modal-badge').className = 'inline-block bg-rose-500/20 text-rose-400 border border-rose-500/40 px-3 py-1 rounded-full text-xs font-bold uppercase tracking-wider mb-3';
            document.getElementById('modal-title').textContent = 'ДОМ РАЗРУШЕН';
            document.getElementById('modal-desc').innerHTML = `Зомби прорвали оборону на <span class="text-amber-400 font-bold">${state.wave}-й волне</span>.<br>Уничтожено врагов: <span class="text-emerald-400 font-bold">${state.kills}</span>.`;
            document.getElementById('modal-enemies-info').classList.add('hidden');
            document.getElementById('btn-start-game').textContent = 'ПОПРОБОВАТЬ СНОВА';
            overlay.classList.remove('hidden');
            updateUI();
        }

        function resetGame() {
            state.running = true;
            state.gameOver = false;
            state.victory = false;
            state.wave = 1;
            state.waveActive = false;
            state.spawnQueue = [];
            state.skipCooldown = 0;
            state.lastDisplayedSkipSec = -1;
            state.money = 120;
            state.kills = 0;

            state.house = {
                level: 1,
                hp: 500,
                maxHp: 500,
                upgradeCost: 80,
                repairCost: 40,
                hitFlash: 0
            };

            state.turrets = {
                count: 0,
                maxCount: 3,
                buyCost: 150,
                dmgLevel: 1,
                damage: 14,
                dmgCost: 110,
                spdLevel: 1,
                fireRate: 1.4,
                spdCost: 120,
                instances: []
            };

            state.ak47 = {
                dmgLevel: 1,
                damage: 25,
                dmgCost: 70,
                spdLevel: 1,
                fireRate: 4.0,
                spdCost: 85,
                cooldown: 0,
                recoil: 0,
                muzzleFlash: 0,
                angle: 0
            };

            state.enemies = [];
            state.bullets = [];
            state.particles = [];
            state.floatingTexts = [];
            state.shells = [];
            state.skipWaveFlash = 0;
            state.screenShake = 0;

            resizeCanvas();
            updateUI();
            startNextWave();
        }

        /**
         * Обновление визуального состояния кнопок скипа волны и 10-секундного прогресс-бара
         */
        function updateSkipButtonUI() {
            const btnWave = document.getElementById('btn-next-wave');
            const btnWaveText = document.getElementById('btn-wave-text');

            const btnSkipWave = document.getElementById('btn-skip-wave');
            const btnSkipLabel = document.getElementById('btn-skip-wave-label');
            const btnSkipBadge = document.getElementById('btn-skip-wave-badge');
            const btnSkipProgress = document.getElementById('btn-skip-wave-progress');

            const canvasSkipBtn = document.getElementById('canvas-skip-btn');
            const canvasSkipLabel = document.getElementById('canvas-skip-label');
            const canvasSkipBadge = document.getElementById('canvas-skip-badge');
            const canvasSkipProgress = document.getElementById('canvas-skip-progress');

            if (state.waveActive) {
                btnWave.classList.add('hidden');
                btnSkipWave.classList.remove('hidden');
                canvasSkipBtn.classList.remove('hidden');

                const isFinalWave = state.wave >= state.maxWaves;
                const onCooldown = state.skipCooldown > 0;

                if (isFinalWave) {
                    btnSkipWave.disabled = true;
                    canvasSkipBtn.disabled = true;

                    btnSkipWave.className = 'relative overflow-hidden bg-slate-800/90 border border-rose-500/40 text-rose-300/80 disabled:cursor-not-allowed font-extrabold text-xs sm:text-sm px-3 py-2 sm:px-4 rounded-xl shadow-lg transition flex items-center gap-1.5';
                    canvasSkipBtn.className = 'absolute bottom-3 right-3 overflow-hidden bg-slate-900/90 border-2 border-rose-500/40 text-rose-300/80 disabled:cursor-not-allowed font-extrabold text-xs sm:text-sm px-4 py-2.5 rounded-2xl shadow-xl transition flex items-center gap-2 z-10';

                    btnSkipProgress.style.width = '0%';
                    canvasSkipProgress.style.width = '0%';
                    btnSkipLabel.textContent = 'ФИНАЛЬНАЯ ВОЛНА';
                    canvasSkipLabel.textContent = 'ФИНАЛЬНАЯ ВОЛНА';
                    btnSkipBadge.classList.add('hidden');
                    canvasSkipBadge.classList.add('hidden');
                } else if (onCooldown) {
                    btnSkipWave.disabled = true;
                    canvasSkipBtn.disabled = true;

                    const secLeft = Math.ceil(state.skipCooldown);
                    const pct = Math.max(0, Math.min(100, ((state.skipCooldownMax - state.skipCooldown) / state.skipCooldownMax) * 100));

                    btnSkipWave.className = 'relative overflow-hidden bg-slate-800 border border-slate-600 text-slate-300 disabled:cursor-not-allowed font-extrabold text-xs sm:text-sm px-3 py-2 sm:px-4 rounded-xl shadow-lg transition flex items-center gap-1.5';
                    canvasSkipBtn.className = 'absolute bottom-3 right-3 overflow-hidden bg-slate-900/95 border-2 border-slate-600 text-slate-300 disabled:cursor-not-allowed font-extrabold text-xs sm:text-sm px-4 py-2.5 rounded-2xl shadow-xl transition flex items-center gap-2 z-10';

                    btnSkipProgress.style.width = `${pct.toFixed(1)}%`;
                    canvasSkipProgress.style.width = `${pct.toFixed(1)}%`;
                    btnSkipLabel.textContent = `ЖДИТЕ ${secLeft}с...`;
                    canvasSkipLabel.textContent = `ЖДИТЕ ${secLeft}с...`;
                    btnSkipBadge.classList.add('hidden');
                    canvasSkipBadge.classList.add('hidden');
                } else {
                    btnSkipWave.disabled = false;
                    canvasSkipBtn.disabled = false;

                    btnSkipWave.className = 'relative overflow-hidden bg-gradient-to-r from-orange-500 to-rose-600 hover:from-orange-400 hover:to-rose-500 border border-amber-300/70 text-white font-extrabold text-xs sm:text-sm px-3 py-2 sm:px-4 rounded-xl shadow-lg shadow-rose-950/60 transition active:scale-95 flex items-center gap-1.5 wave-ready-btn';
                    canvasSkipBtn.className = 'absolute bottom-3 right-3 overflow-hidden bg-gradient-to-r from-orange-500 to-rose-600 hover:from-orange-400 hover:to-rose-500 border-2 border-amber-300/80 text-white font-extrabold text-xs sm:text-sm px-4 py-2.5 rounded-2xl shadow-xl shadow-rose-950/70 transition active:scale-95 flex items-center gap-2 z-10 wave-ready-btn';

                    btnSkipProgress.style.width = '100%';
                    canvasSkipProgress.style.width = '100%';
                    btnSkipLabel.textContent = 'СКИП ВОЛНЫ';
                    canvasSkipLabel.textContent = 'СКИП ВОЛНЫ';
                    btnSkipBadge.classList.remove('hidden');
                    canvasSkipBadge.classList.remove('hidden');
                }
            } else {
                btnWave.classList.remove('hidden');
                btnSkipWave.classList.add('hidden');
                canvasSkipBtn.classList.add('hidden');

                if (state.victory) {
                    btnWave.disabled = true;
                    btnWaveText.textContent = 'Победа!';
                } else {
                    btnWave.disabled = false;
                    btnWave.classList.add('wave-ready-btn');
                    btnWaveText.textContent = state.wave === 20 ? 'БОСС (Волна 20)' : `Начать волну ${state.wave}`;
                }
            }
        }

        /**
         * Обновление интерфейса (HUD и карточки прокачки)
         */
        function updateUI() {
            document.getElementById('hud-house-lvl').textContent = state.house.level;
            document.getElementById('hud-hp-text').textContent = `${Math.max(0, Math.ceil(state.house.hp))} / ${state.house.maxHp}`;
            const hpPct = Math.max(0, Math.min(100, (state.house.hp / state.house.maxHp) * 100));
            const hpBar = document.getElementById('hud-hp-bar');
            hpBar.style.width = `${hpPct}%`;
            if (hpPct > 55) {
                hpBar.className = 'h-full bg-gradient-to-r from-emerald-500 to-green-400 rounded-full transition-all duration-200';
            } else if (hpPct > 25) {
                hpBar.className = 'h-full bg-gradient-to-r from-amber-500 to-yellow-400 rounded-full transition-all duration-200';
            } else {
                hpBar.className = 'h-full bg-gradient-to-r from-rose-600 to-red-500 rounded-full transition-all duration-200';
            }

            document.getElementById('hud-wave').textContent = state.wave;
            document.getElementById('hud-enemies').textContent = state.enemies.length + state.spawnQueue.length;
            document.getElementById('hud-money').textContent = state.money;
            document.getElementById('hud-kills').textContent = state.kills;

            // Обновляем кнопки волны и таймер скипа
            updateSkipButtonUI();

            // Ветка 1: Дом
            document.getElementById('stat-house-maxhp').textContent = state.house.maxHp;
            document.getElementById('lvl-house').textContent = state.house.level;
            document.getElementById('cost-house').textContent = state.house.upgradeCost;
            document.getElementById('btn-upg-house').disabled = state.money < state.house.upgradeCost;

            const isDamaged = state.house.hp < state.house.maxHp;
            document.getElementById('cost-repair').textContent = state.house.repairCost;
            document.getElementById('repair-status').textContent = isDamaged ? `-${Math.ceil(state.house.maxHp - state.house.hp)} HP` : 'Целый';
            document.getElementById('btn-repair-house').disabled = !isDamaged || state.money < state.house.repairCost;

            // Ветка 2: Турели
            document.getElementById('stat-turret-count').textContent = `${state.turrets.count} / ${state.turrets.maxCount}`;
            document.getElementById('lvl-turret-count').textContent = state.turrets.count;
            const btnBuyTurret = document.getElementById('btn-buy-turret');
            if (state.turrets.count >= state.turrets.maxCount) {
                document.getElementById('cost-turret-wrap').textContent = 'МАКС';
                btnBuyTurret.disabled = true;
            } else {
                document.getElementById('cost-turret').textContent = state.turrets.buyCost;
                btnBuyTurret.disabled = state.money < state.turrets.buyCost;
            }

            document.getElementById('stat-turret-dmg').textContent = state.turrets.damage;
            document.getElementById('lvl-turret-dmg').textContent = state.turrets.dmgLevel;
            document.getElementById('cost-turret-dmg').textContent = state.turrets.dmgCost;
            document.getElementById('btn-upg-turret-dmg').disabled = state.turrets.count === 0 || state.money < state.turrets.dmgCost;

            document.getElementById('stat-turret-spd').textContent = state.turrets.fireRate.toFixed(1);
            document.getElementById('lvl-turret-spd').textContent = state.turrets.spdLevel;
            document.getElementById('cost-turret-spd').textContent = state.turrets.spdCost;
            document.getElementById('btn-upg-turret-spd').disabled = state.turrets.count === 0 || state.money < state.turrets.spdCost;

            // Ветка 3: АК-47
            const dps = Math.round(state.ak47.damage * state.ak47.fireRate);
            document.getElementById('stat-ak-dps').textContent = dps;
            document.getElementById('stat-ak-dmg').textContent = state.ak47.damage;
            document.getElementById('lvl-ak-dmg').textContent = state.ak47.dmgLevel;
            document.getElementById('cost-ak-dmg').textContent = state.ak47.dmgCost;
            document.getElementById('btn-upg-ak-dmg').disabled = state.money < state.ak47.dmgCost;

            document.getElementById('stat-ak-spd').textContent = state.ak47.fireRate.toFixed(1);
            document.getElementById('lvl-ak-spd').textContent = state.ak47.spdLevel;
            document.getElementById('cost-ak-spd').textContent = state.ak47.spdCost;
            document.getElementById('btn-upg-ak-spd').disabled = state.money < state.ak47.spdCost;
        }

        /**
         * ============================================================================
         * ВВОД ИГРОКА (МЫШЬ И СЕНСОРНЫЙ ЭКРАН)
         * ============================================================================
         */
        function updatePointerPos(clientX, clientY) {
            const rect = canvas.getBoundingClientRect();
            state.pointer.x = clientX - rect.left;
            state.pointer.y = clientY - rect.top;
        }

        canvas.addEventListener('mousedown', (e) => {
            if (e.button !== 0) return;
            sfx.init();
            state.pointer.isDown = true;
            updatePointerPos(e.clientX, e.clientY);
        });

        window.addEventListener('mousemove', (e) => {
            updatePointerPos(e.clientX, e.clientY);
        });

        window.addEventListener('mouseup', () => {
            state.pointer.isDown = false;
        });

        canvas.addEventListener('touchstart', (e) => {
            e.preventDefault();
            sfx.init();
            state.pointer.isDown = true;
            const t = e.touches[0];
            updatePointerPos(t.clientX, t.clientY);
        }, { passive: false });

        canvas.addEventListener('touchmove', (e) => {
            e.preventDefault();
            const t = e.touches[0];
            updatePointerPos(t.clientX, t.clientY);
        }, { passive: false });

        canvas.addEventListener('touchend', () => {
            state.pointer.isDown = false;
        });

        /**
         * ============================================================================
         * ИГРОВАЯ ЛОГИКА И ОБНОВЛЕНИЕ КАДРА
         * ============================================================================
         */
        function spawnEnemy(spec) {
            const base = ZOMBIE_TYPES[spec.type];
            const margin = Math.max(40, base.radius + 14);
            const y = margin + Math.random() * (canvas.height - margin * 2);
            const maxHp = Math.round(base.hp * spec.hpScale);

            state.enemies.push({
                type: spec.type,
                name: base.name,
                x: canvas.width + base.radius + 15,
                y: y,
                hp: maxHp,
                maxHp: maxHp,
                speed: base.speed * (0.94 + Math.random() * 0.12),
                damage: Math.round(base.damage * (1 + (state.wave - 1) * 0.06)),
                reward: base.reward,
                radius: base.radius,
                color: base.color,
                headColor: base.headColor,
                attackRate: base.attackRate,
                attackTimer: 0,
                hitFlash: 0,
                walkPhase: Math.random() * Math.PI * 2,
                isWolf: !!base.isWolf,
                isMiniBoss: !!base.isMiniBoss,
                isBoss: !!base.isBoss
            });
        }

        function fireAK47() {
            const p = getPlayerPos();
            const angle = Math.atan2(state.pointer.y - p.y, state.pointer.x - p.x);
            state.ak47.angle = angle;

            const spread = (Math.random() - 0.5) * 0.055;
            const finalAngle = angle + spread;
            const barrelLen = 36;
            const bx = p.x + Math.cos(angle) * barrelLen;
            const by = p.y + Math.sin(angle) * barrelLen;

            state.bullets.push({
                x: bx,
                y: by,
                vx: Math.cos(finalAngle) * 950,
                vy: Math.sin(finalAngle) * 950,
                damage: state.ak47.damage,
                color: '#fbbf24',
                radius: 3.5,
                isTurret: false
            });

            state.shells.push({
                x: p.x + Math.cos(angle) * 14,
                y: p.y + Math.sin(angle) * 14,
                vx: -Math.sin(angle) * (40 + Math.random() * 40) + (Math.random() - 0.5) * 30,
                vy: Math.cos(angle) * (40 + Math.random() * 40) - 50,
                rot: Math.random() * Math.PI,
                vrot: (Math.random() - 0.5) * 15,
                life: 0.65
            });

            state.ak47.recoil = 6;
            state.ak47.muzzleFlash = 0.05;
            sfx.playAK47();
        }

        function updateTurrets(dt) {
            for (const t of state.turrets.instances) {
                t.recoil = Math.max(0, t.recoil - dt * 28);
                t.muzzleFlash = Math.max(0, t.muzzleFlash - dt);
                t.cooldown -= dt;

                if (state.enemies.length === 0) continue;

                let target = null;
                let minDist = Infinity;
                for (const e of state.enemies) {
                    const dist = Math.hypot(e.x - t.x, e.y - t.y);
                    if (dist < minDist) {
                        minDist = dist;
                        target = e;
                    }
                }

                if (target) {
                    t.angle = Math.atan2(target.y - t.y, target.x - t.x);

                    if (t.cooldown <= 0) {
                        t.cooldown = 1 / state.turrets.fireRate;
                        const bx = t.x + Math.cos(t.angle) * 24;
                        const by = t.y + Math.sin(t.angle) * 24;

                        state.bullets.push({
                            x: bx,
                            y: by,
                            vx: Math.cos(t.angle) * 820,
                            vy: Math.sin(t.angle) * 820,
                            damage: state.turrets.damage,
                            color: '#38bdf8',
                            radius: 3,
                            isTurret: true
                        });

                        t.recoil = 4.5;
                        t.muzzleFlash = 0.045;
                        sfx.playTurret();
                    }
                }
            }
        }

        function spawnBlood(x, y, color = '#dc2626', count = 6) {
            for (let i = 0; i < count; i++) {
                const ang = Math.random() * Math.PI * 2;
                const spd = 40 + Math.random() * 140;
                state.particles.push({
                    x,
                    y,
                    vx: Math.cos(ang) * spd,
                    vy: Math.sin(ang) * spd,
                    radius: 2 + Math.random() * 3.5,
                    color,
                    life: 0.35 + Math.random() * 0.3,
                    maxLife: 0.65
                });
            }
        }

        function addFloatingText(x, y, text, color = '#fbbf24') {
            state.floatingTexts.push({
                x,
                y,
                text,
                color,
                life: 1.05
            });
        }

        function update(dt) {
            if (!state.running || state.gameOver || state.victory) return;

            state.house.hitFlash = Math.max(0, state.house.hitFlash - dt * 4);
            state.skipWaveFlash = Math.max(0, state.skipWaveFlash - dt * 2.2);
            state.screenShake = Math.max(0, state.screenShake - dt * 25);
            state.ak47.recoil = Math.max(0, state.ak47.recoil - dt * 35);
            state.ak47.muzzleFlash = Math.max(0, state.ak47.muzzleFlash - dt);

            const p = getPlayerPos();
            state.ak47.angle = Math.atan2(state.pointer.y - p.y, state.pointer.x - p.x);

            state.ak47.cooldown -= dt;
            if (state.pointer.isDown && state.ak47.cooldown <= 0) {
                state.ak47.cooldown = 1 / state.ak47.fireRate;
                fireAK47();
            }

            updateTurrets(dt);

            if (state.waveActive) {
                // Отсчёт 10-секундной перезарядки кнопки скипа волны
                if (state.skipCooldown > 0) {
                    state.skipCooldown = Math.max(0, state.skipCooldown - dt);
                    updateSkipButtonUI();
                }

                if (state.spawnQueue.length > 0) {
                    state.spawnTimer -= dt;
                    if (state.spawnTimer <= 0) {
                        const nextEnemy = state.spawnQueue.shift();
                        spawnEnemy(nextEnemy);
                        state.spawnTimer = state.spawnInterval * (0.75 + Math.random() * 0.5);
                        updateUI();
                    }
                } else if (state.enemies.length === 0) {
                    onWaveCleared();
                }
            } else if (state.prepTimer > 0) {
                const prevSec = Math.ceil(state.prepTimer);
                state.prepTimer -= dt;
                if (state.prepTimer <= 0) {
                    state.prepTimer = 0;
                    startNextWave();
                } else if (Math.ceil(state.prepTimer) !== prevSec) {
                    updateUI();
                }
            }

            for (let i = state.bullets.length - 1; i >= 0; i--) {
                const b = state.bullets[i];
                b.x += b.vx * dt;
                b.y += b.vy * dt;

                if (b.x < 0 || b.x > canvas.width + 50 || b.y < 0 || b.y > canvas.height) {
                    state.bullets.splice(i, 1);
                    continue;
                }

                for (let j = state.enemies.length - 1; j >= 0; j--) {
                    const e = state.enemies[j];
                    const dist = Math.hypot(b.x - e.x, b.y - e.y);
                    if (dist <= e.radius + b.radius) {
                        e.hp -= b.damage;
                        e.hitFlash = 0.08;
                        spawnBlood(b.x, b.y, e.isBoss ? '#f43f5e' : '#ef4444', 4);
                        state.bullets.splice(i, 1);

                        if (e.hp <= 0) {
                            state.money += e.reward;
                            state.kills++;
                            spawnBlood(e.x, e.y, '#991b1b', e.isBoss ? 35 : 12);
                            addFloatingText(e.x, e.y - 10, `+$${e.reward}`, '#fbbf24');
                            sfx.playZombieDie(e.isBoss || e.isMiniBoss);
                            if (e.isBoss) state.screenShake = 14;
                            state.enemies.splice(j, 1);
                            updateUI();
                        }
                        break;
                    }
                }
            }

            const wallX = getHouseWallX();
            for (let i = state.enemies.length - 1; i >= 0; i--) {
                const e = state.enemies[i];
                e.hitFlash = Math.max(0, e.hitFlash - dt);
                e.walkPhase += dt * (e.speed * 0.14);

                const stopX = wallX + e.radius + 6;
                if (e.x > stopX) {
                    e.x -= e.speed * dt;
                } else {
                    e.x = stopX;
                    e.attackTimer -= dt;
                    if (e.attackTimer <= 0) {
                        e.attackTimer = e.attackRate;
                        state.house.hp -= e.damage;
                        state.house.hitFlash = 1.0;
                        state.screenShake = e.isBoss ? 12 : 4;
                        sfx.playHouseHit();
                        addFloatingText(wallX - 15, e.y, `-${e.damage}`, '#f43f5e');
                        updateUI();

                        if (state.house.hp <= 0) {
                            state.house.hp = 0;
                            updateUI();
                            triggerGameOver();
                            return;
                        }
                    }
                }
            }

            for (let i = state.particles.length - 1; i >= 0; i--) {
                const pt = state.particles[i];
                pt.x += pt.vx * dt;
                pt.y += pt.vy * dt;
                pt.vx *= 0.92;
                pt.vy *= 0.92;
                pt.life -= dt;
                if (pt.life <= 0) state.particles.splice(i, 1);
            }

            for (let i = state.shells.length - 1; i >= 0; i--) {
                const sh = state.shells[i];
                sh.x += sh.vx * dt;
                sh.y += sh.vy * dt;
                sh.vy += 220 * dt;
                sh.rot += sh.vrot * dt;
                sh.life -= dt;
                if (sh.life <= 0) state.shells.splice(i, 1);
            }

            for (let i = state.floatingTexts.length - 1; i >= 0; i--) {
                const ft = state.floatingTexts[i];
                ft.y -= 34 * dt;
                ft.life -= dt;
                if (ft.life <= 0) state.floatingTexts.splice(i, 1);
            }
        }

        /**
         * ============================================================================
         * ОТРИСОВКА (CANVAS RENDERING)
         * ============================================================================
         */
        function draw() {
            const w = canvas.width;
            const h = canvas.height;

            ctx.save();
            if (state.screenShake > 0.2) {
                const sx = (Math.random() - 0.5) * state.screenShake;
                const sy = (Math.random() - 0.5) * state.screenShake;
                ctx.translate(sx, sy);
            }

            // 1. Фон: земля / газон / дорога зомби
            const bgGrad = ctx.createLinearGradient(0, 0, w, 0);
            bgGrad.addColorStop(0, '#1e293b');
            bgGrad.addColorStop(0.22, '#1a2e22');
            bgGrad.addColorStop(1, '#14241b');
            ctx.fillStyle = bgGrad;
            ctx.fillRect(0, 0, w, h);

            ctx.strokeStyle = 'rgba(255, 255, 255, 0.03)';
            ctx.lineWidth = 1;
            const gridSize = 48;
            for (let gx = 0; gx < w; gx += gridSize) {
                ctx.beginPath();
                ctx.moveTo(gx, 0);
                ctx.lineTo(gx, h);
                ctx.stroke();
            }
            for (let gy = 0; gy < h; gy += gridSize) {
                ctx.beginPath();
                ctx.moveTo(0, gy);
                ctx.lineTo(w, gy);
                ctx.stroke();
            }

            const wallX = getHouseWallX();
            ctx.fillStyle = 'rgba(15, 23, 42, 0.35)';
            ctx.fillRect(wallX, h * 0.12, w - wallX, h * 0.76);

            // 2. Отрисовка ДОМА (слева)
            drawHouse(wallX, h);

            // 3. Отрисовка ТУРЕЛЕЙ (до 3 шт.)
            drawTurrets();

            // 4. Отрисовка ИГРОКА С АК-47
            drawPlayerAK47();

            // 5. Гильзы и частицы
            for (const sh of state.shells) {
                ctx.save();
                ctx.translate(sh.x, sh.y);
                ctx.rotate(sh.rot);
                ctx.fillStyle = '#f59e0b';
                ctx.fillRect(-2.5, -1, 5, 2);
                ctx.restore();
            }

            for (const pt of state.particles) {
                ctx.globalAlpha = Math.max(0, pt.life / pt.maxLife);
                ctx.fillStyle = pt.color;
                ctx.beginPath();
                ctx.arc(pt.x, pt.y, pt.radius, 0, Math.PI * 2);
                ctx.fill();
            }
            ctx.globalAlpha = 1;

            // 6. Зомби
            const sortedEnemies = [...state.enemies].sort((a, b) => a.y - b.y);
            for (const e of sortedEnemies) {
                drawZombie(e);
            }

            // 7. Пули
            for (const b of state.bullets) {
                ctx.save();
                ctx.fillStyle = b.color;
                ctx.shadowColor = b.color;
                ctx.shadowBlur = 8;
                ctx.beginPath();
                ctx.arc(b.x, b.y, b.radius, 0, Math.PI * 2);
                ctx.fill();

                ctx.strokeStyle = b.isTurret ? 'rgba(56, 189, 248, 0.45)' : 'rgba(251, 191, 36, 0.45)';
                ctx.lineWidth = b.radius * 1.4;
                ctx.beginPath();
                ctx.moveTo(b.x, b.y);
                ctx.lineTo(b.x - b.vx * 0.025, b.y - b.vy * 0.025);
                ctx.stroke();
                ctx.restore();
            }

            // 8. Всплывающие числа урона и наград
            ctx.font = '800 13px Inter, sans-serif';
            ctx.textAlign = 'center';
            for (const ft of state.floatingTexts) {
                ctx.globalAlpha = Math.min(1, ft.life * 1.4);
                ctx.fillStyle = '#0f172a';
                ctx.fillText(ft.text, ft.x + 1, ft.y + 1);
                ctx.fillStyle = ft.color;
                ctx.fillText(ft.text, ft.x, ft.y);
            }
            ctx.globalAlpha = 1;

            // 9. Эффект энергетической волны при пропуске волны
            if (state.skipWaveFlash > 0) {
                ctx.save();
                ctx.fillStyle = `rgba(168, 85, 247, ${state.skipWaveFlash * 0.28})`;
                ctx.fillRect(0, 0, w, h);
                ctx.restore();
            }

            // 10. Прицел в позиции курсора
            drawCrosshair(state.pointer.x, state.pointer.y);

            ctx.restore();
        }

        function drawHouse(wallX, h) {
            ctx.save();
            const houseWidth = wallX - 14;
            const topY = 18;
            const houseH = h - 36;

            ctx.fillStyle = 'rgba(0, 0, 0, 0.45)';
            ctx.fillRect(18, topY + 6, houseWidth, houseH);

            ctx.fillStyle = state.house.hitFlash > 0 ? '#7f1d1d' : '#334155';
            ctx.strokeStyle = state.house.level >= 5 ? '#10b981' : '#64748b';
            ctx.lineWidth = 3;
            ctx.beginPath();
            ctx.roundRect(12, topY, houseWidth, houseH, 12);
            ctx.fill();
            ctx.stroke();

            ctx.fillStyle = '#1e293b';
            ctx.beginPath();
            ctx.roundRect(22, topY + 14, houseWidth - 26, houseH - 28, 8);
            ctx.fill();

            ctx.strokeStyle = 'rgba(148, 163, 184, 0.14)';
            ctx.lineWidth = 2;
            for (let y = topY + 35; y < topY + houseH - 20; y += 34) {
                ctx.beginPath();
                ctx.moveTo(24, y);
                ctx.lineTo(wallX - 18, y);
                ctx.stroke();
            }

            const wallColor = state.house.level >= 7 ? '#34d399' : state.house.level >= 4 ? '#38bdf8' : '#94a3b8';
            ctx.fillStyle = state.house.hitFlash > 0 ? '#ef4444' : wallColor;
            ctx.fillRect(wallX - 10, topY + 6, 12, houseH - 12);

            ctx.fillStyle = '#475569';
            for (let sy = topY + 20; sy < topY + houseH - 20; sy += 28) {
                ctx.beginPath();
                ctx.moveTo(wallX + 2, sy - 6);
                ctx.lineTo(wallX + 12, sy);
                ctx.lineTo(wallX + 2, sy + 6);
                ctx.closePath();
                ctx.fill();
            }

            ctx.save();
            ctx.translate(34, h * 0.5);
            ctx.rotate(-Math.PI / 2);
            ctx.fillStyle = 'rgba(226, 232, 240, 0.35)';
            ctx.font = '800 13px "Russo One", sans-serif';
            ctx.textAlign = 'center';
            ctx.fillText(`ДОМ • УР. ${state.house.level}`, 0, 0);
            ctx.restore();

            ctx.restore();
        }

        function drawTurrets() {
            for (const t of state.turrets.instances) {
                ctx.save();
                ctx.translate(t.x, t.y);

                ctx.fillStyle = '#0f172a';
                ctx.strokeStyle = '#0284c7';
                ctx.lineWidth = 2.5;
                ctx.beginPath();
                ctx.arc(0, 0, 15, 0, Math.PI * 2);
                ctx.fill();
                ctx.stroke();

                ctx.rotate(t.angle);
                const rx = -t.recoil;

                ctx.fillStyle = '#38bdf8';
                ctx.fillRect(rx + 4, -5, 22, 3.5);
                ctx.fillRect(rx + 4, 1.5, 22, 3.5);

                ctx.fillStyle = '#0369a1';
                ctx.beginPath();
                ctx.arc(rx, 0, 9.5, 0, Math.PI * 2);
                ctx.fill();

                if (t.muzzleFlash > 0) {
                    ctx.fillStyle = '#bae6fd';
                    ctx.beginPath();
                    ctx.arc(rx + 28, 0, 7, 0, Math.PI * 2);
                    ctx.fill();
                }

                ctx.restore();
            }
        }

        function drawPlayerAK47() {
            const p = getPlayerPos();
            ctx.save();
            ctx.translate(p.x, p.y);

            ctx.fillStyle = 'rgba(0,0,0,0.4)';
            ctx.beginPath();
            ctx.arc(2, 4, 17, 0, Math.PI * 2);
            ctx.fill();

            ctx.rotate(state.ak47.angle);
            const rx = -state.ak47.recoil;

            ctx.fillStyle = '#b45309';
            ctx.fillRect(rx - 10, -3.5, 14, 7);

            ctx.fillStyle = '#1e293b';
            ctx.fillRect(rx + 2, -4, 18, 8);

            ctx.fillStyle = '#d97706';
            ctx.fillRect(rx + 18, -3.2, 10, 6.4);

            ctx.fillStyle = '#0f172a';
            ctx.fillRect(rx + 28, -2, 12, 4);

            ctx.fillStyle = '#334155';
            ctx.beginPath();
            ctx.arc(rx + 12, 6, 4.5, 0, Math.PI);
            ctx.fill();

            ctx.fillStyle = '#10b981';
            ctx.strokeStyle = '#064e3b';
            ctx.lineWidth = 2.5;
            ctx.beginPath();
            ctx.arc(0, 0, 14, 0, Math.PI * 2);
            ctx.fill();
            ctx.stroke();

            ctx.fillStyle = '#fde68a';
            ctx.beginPath();
            ctx.arc(2, 0, 7.5, 0, Math.PI * 2);
            ctx.fill();

            if (state.ak47.muzzleFlash > 0) {
                ctx.fillStyle = '#fef08a';
                ctx.beginPath();
                ctx.moveTo(rx + 40, 0);
                ctx.lineTo(rx + 56, -7);
                ctx.lineTo(rx + 51, 0);
                ctx.lineTo(rx + 56, 7);
                ctx.closePath();
                ctx.fill();
            }

            ctx.restore();
        }

        function drawZombie(e) {
            ctx.save();
            ctx.translate(e.x, e.y);

            const wobble = Math.sin(e.walkPhase) * (e.isWolf ? 3.5 : 2.2);

            ctx.fillStyle = 'rgba(0, 0, 0, 0.38)';
            ctx.beginPath();
            ctx.ellipse(2, e.radius * 0.65, e.radius * 0.95, e.radius * 0.45, 0, 0, Math.PI * 2);
            ctx.fill();

            if (e.isWolf) {
                ctx.fillStyle = e.hitFlash > 0 ? '#ffffff' : e.color;
                ctx.beginPath();
                ctx.ellipse(0, wobble * 0.5, e.radius * 1.25, e.radius * 0.72, 0, 0, Math.PI * 2);
                ctx.fill();

                ctx.fillStyle = e.hitFlash > 0 ? '#ffffff' : e.headColor;
                ctx.beginPath();
                ctx.arc(-e.radius * 0.85, wobble * 0.5, e.radius * 0.58, 0, Math.PI * 2);
                ctx.fill();

                ctx.fillStyle = '#f43f5e';
                ctx.beginPath();
                ctx.arc(-e.radius * 1.05, -3 + wobble * 0.5, 2.2, 0, Math.PI * 2);
                ctx.arc(-e.radius * 1.05, 3 + wobble * 0.5, 2.2, 0, Math.PI * 2);
                ctx.fill();
            } else {
                const armReach = e.radius * 1.15;
                ctx.strokeStyle = e.hitFlash > 0 ? '#ffffff' : e.color;
                ctx.lineWidth = e.isBoss ? 11 : e.isMiniBoss ? 8 : 5;
                ctx.lineCap = 'round';

                ctx.beginPath();
                ctx.moveTo(0, -e.radius * 0.6);
                ctx.lineTo(-armReach, -e.radius * 0.45 + wobble);
                ctx.stroke();

                ctx.beginPath();
                ctx.moveTo(0, e.radius * 0.6);
                ctx.lineTo(-armReach, e.radius * 0.45 - wobble);
                ctx.stroke();

                ctx.fillStyle = e.hitFlash > 0 ? '#ffffff' : e.color;
                ctx.beginPath();
                ctx.arc(0, 0, e.radius, 0, Math.PI * 2);
                ctx.fill();

                if (e.isBoss || e.isMiniBoss) {
                    ctx.strokeStyle = e.isBoss ? '#fda4af' : '#fdba74';
                    ctx.lineWidth = e.isBoss ? 4 : 2.5;
                    ctx.stroke();
                }

                ctx.fillStyle = e.hitFlash > 0 ? '#ffffff' : e.headColor;
                ctx.beginPath();
                ctx.arc(-e.radius * 0.22, wobble * 0.4, e.radius * 0.56, 0, Math.PI * 2);
                ctx.fill();

                ctx.fillStyle = e.isBoss ? '#fef08a' : '#ef4444';
                ctx.beginPath();
                ctx.arc(-e.radius * 0.48, -e.radius * 0.2 + wobble * 0.4, e.isBoss ? 4 : 2.2, 0, Math.PI * 2);
                ctx.arc(-e.radius * 0.48, e.radius * 0.2 + wobble * 0.4, e.isBoss ? 4 : 2.2, 0, Math.PI * 2);
                ctx.fill();
            }

            if (e.hp < e.maxHp || e.isBoss || e.isMiniBoss) {
                const barW = Math.max(28, e.radius * 2.1);
                const barH = e.isBoss ? 7 : 4.5;
                const barY = -e.radius - (e.isBoss ? 18 : 11);

                ctx.fillStyle = 'rgba(15, 23, 42, 0.85)';
                ctx.fillRect(-barW / 2, barY, barW, barH);

                const pct = Math.max(0, e.hp / e.maxHp);
                ctx.fillStyle = e.isBoss ? '#f43f5e' : e.isMiniBoss ? '#f97316' : '#22c55e';
                ctx.fillRect(-barW / 2, barY, barW * pct, barH);

                if (e.isBoss) {
                    ctx.fillStyle = '#ffe4e6';
                    ctx.font = '800 11px "Russo One", sans-serif';
                    ctx.textAlign = 'center';
                    ctx.fillText(`БОСС (${Math.ceil(e.hp)})`, 0, barY - 4);
                }
            }

            ctx.restore();
        }

        function drawCrosshair(x, y) {
            ctx.save();
            ctx.translate(x, y);
            ctx.strokeStyle = state.pointer.isDown ? '#f59e0b' : 'rgba(248, 250, 252, 0.75)';
            ctx.lineWidth = 2;

            ctx.beginPath();
            ctx.arc(0, 0, 11, 0, Math.PI * 2);
            ctx.stroke();

            ctx.beginPath();
            ctx.moveTo(-16, 0); ctx.lineTo(-6, 0);
            ctx.moveTo(6, 0); ctx.lineTo(16, 0);
            ctx.moveTo(0, -16); ctx.lineTo(0, -6);
            ctx.moveTo(0, 6); ctx.lineTo(0, 16);
            ctx.stroke();

            ctx.fillStyle = '#ef4444';
            ctx.beginPath();
            ctx.arc(0, 0, 2, 0, Math.PI * 2);
            ctx.fill();
            ctx.restore();
        }

        /**
         * ============================================================================
         * ГЛАВНЫЙ ИГРОВОЙ ЦИКЛ
         * ============================================================================
         */
        let lastTime = 0;
        function gameLoop(timestamp) {
            const dt = Math.min(0.05, (timestamp - lastTime) / 1000 || 0);
            lastTime = timestamp;

            update(dt);
            draw();

            requestAnimationFrame(gameLoop);
        }

        window.onload = function () {
            resizeCanvas();
            updateUI();
            requestAnimationFrame(gameLoop);
        };
    </script>
</body>
</html>

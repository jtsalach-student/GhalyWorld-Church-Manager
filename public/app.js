(() => {
  // Mobile menu toggle
  const menuToggle = document.getElementById('menu-toggle');
  const mobileNav = document.getElementById('mobile-nav');
  if (menuToggle && mobileNav) {
    menuToggle.addEventListener('click', () => {
      const open = mobileNav.classList.toggle('open');
      menuToggle.setAttribute('aria-expanded', String(open));
      menuToggle.textContent = open ? 'Close' : 'Menu';
    });
    mobileNav.querySelectorAll('a').forEach((link) => {
      link.addEventListener('click', () => {
        mobileNav.classList.remove('open');
        menuToggle.setAttribute('aria-expanded', 'false');
        menuToggle.textContent = 'Menu';
      });
    });
  }

  // Hero Workspace Architecture Explorer (Zero sample data — pure product capabilities)
  const moduleData = {
    today: {
      title: 'Role-Aware Today Dashboard',
      desc: 'Every leader opens directly to their assigned priorities, upcoming services, and clear accountability—without clutter from other ministries.',
      iconClass: 'icon-box icon-primary',
      iconSvg: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="7" height="9" x="3" y="3" rx="1"/><rect width="7" height="5" x="14" y="3" rx="1"/><rect width="7" height="9" x="14" y="12" rx="1"/><rect width="7" height="5" x="3" y="16" rx="1"/></svg>',
      points: [
        'Senior pastor oversight across branches, attendance trends, and pastoral care health',
        'Role-tailored daily checklists for branch pastors, Sunday school leaders, and recorders',
        'Starts completely clean when you create your church—no prefilled dummy records',
      ],
    },
    care: {
      title: 'People Directory & 48h First-Timer Care',
      desc: 'Keep every newcomer visible from Sunday arrival through follow-up calls, pastoral visits, and group belonging.',
      iconClass: 'icon-box icon-teal',
      iconSvg: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/></svg>',
      points: [
        'Named owner assignment with an immutable 48-hour follow-up deadline per first-timer',
        'Confidential pastoral care notes restricted to authorized pastors and care coordinators',
        'Least-privilege directory visibility scoped by role and assigned branch',
      ],
    },
    activities: {
      title: 'Services, Attendance & Reporting',
      desc: 'Schedule recurring services, midweek gatherings, rehearsals, and outreaches with fast attendance and report capture.',
      iconClass: 'icon-box icon-amber',
      iconSvg: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="18" height="18" x="3" y="4" rx="2"/><path d="M16 2v4"/><path d="M8 2v4"/><path d="M3 10h18"/></svg>',
      points: [
        'Track adult attendance, under-12 Sunday school counts, new converts, and first-timers',
        'Bulk import historical spreadsheets via CSV or XLSX directly into your church timeline',
        'Offline attendance queueing that syncs cleanly once connectivity returns',
      ],
    },
    finance: {
      title: 'Two-Person Finance Ledger',
      desc: 'Maintain transparent church stewardship across cash, bank, and Mobile Money with strong server-enforced controls.',
      iconClass: 'icon-box icon-emerald',
      iconSvg: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 2v20"/><path d="M17 5H9.5a3.5 3.5 0 0 0 0 7h5a3.5 3.5 0 0 1 0 7H6"/></svg>',
      points: [
        'Server-enforced separation of duties: creators cannot approve their own entries',
        'Audited single-reversal workflow instead of silent deletion or overwrites',
        'Multi-currency totals with internal branch transfers separated from external income',
      ],
    },
    branches: {
      title: 'Multi-Branch & Leadership Governance',
      desc: 'Scale smoothly from one local church to multiple branches without losing oversight or mixing branch permissions.',
      iconClass: 'icon-box icon-violet',
      iconSvg: '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 22V4a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v18Z"/><path d="M6 12H4a2 2 0 0 0-2 2v6a2 2 0 0 0 2 2h2"/><path d="M18 9h2a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-2"/></svg>',
      points: [
        'Invite branch pastors and team leads using time-limited, email-bound invitation tokens',
        'Branch-scoped data access for local leaders with consolidated oversight for Senior Pastors',
        'Safe leadership transitions that preserve historical records and care continuity',
      ],
    },
  };

  const checkSvg =
    '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20 6 9 17l-5-5"/></svg>';

  const tabBtns = Array.from(document.querySelectorAll('.module-tab'));
  const modIcon = document.getElementById('mod-icon');
  const modTitle = document.getElementById('mod-title');
  const modDesc = document.getElementById('mod-desc');
  const modPoints = document.getElementById('mod-points');

  tabBtns.forEach((btn) => {
    btn.addEventListener('click', () => {
      const key = btn.getAttribute('data-module') || 'today';
      const data = moduleData[key];
      if (!data) return;

      tabBtns.forEach((b) => {
        const isActive = b === btn;
        b.classList.toggle('active', isActive);
        b.setAttribute('aria-selected', String(isActive));
      });

      if (modIcon) {
        modIcon.className = data.iconClass;
        modIcon.innerHTML = data.iconSvg;
      }
      if (modTitle) modTitle.textContent = data.title;
      if (modDesc) modDesc.textContent = data.desc;
      if (modPoints) {
        modPoints.innerHTML = '';
        data.points.forEach((point) => {
          const li = document.createElement('li');
          li.innerHTML = checkSvg;
          const span = document.createElement('span');
          span.textContent = point;
          li.appendChild(span);
          modPoints.appendChild(li);
        });
      }
    });
  });

  // Interactive 4-Step Care Workflow
  const stepCards = Array.from(document.querySelectorAll('#wf-steps .step-card'));
  const statusEl = document.getElementById('wf-status');
  const playBtn = document.getElementById('wf-play');
  const prevBtn = document.getElementById('wf-prev');
  const nextBtn = document.getElementById('wf-next');
  const resetBtn = document.getElementById('wf-reset');

  const stepNames = [
    'Capture at service',
    '48-hour clock starts',
    'Log outcomes honestly',
    'Visit or group integration',
  ];

  let activeStep = 0;
  let timer = null;

  function renderStep(idx) {
    if (!stepCards.length) return;
    activeStep = Math.max(0, Math.min(stepCards.length - 1, idx));
    stepCards.forEach((card, i) => {
      card.classList.toggle('active', i === activeStep);
    });
    if (statusEl) {
      statusEl.textContent = `Step ${activeStep + 1} of ${stepCards.length}: ${stepNames[activeStep] || ''}`;
    }
  }

  function stopPlayback() {
    if (timer) {
      clearInterval(timer);
      timer = null;
    }
    if (playBtn) playBtn.textContent = 'Play sequence';
  }

  if (playBtn && stepCards.length) {
    playBtn.addEventListener('click', () => {
      if (timer) {
        stopPlayback();
        return;
      }
      if (activeStep >= stepCards.length - 1) {
        renderStep(0);
      }
      playBtn.textContent = 'Pause sequence';
      timer = setInterval(() => {
        if (activeStep >= stepCards.length - 1) {
          stopPlayback();
        } else {
          renderStep(activeStep + 1);
        }
      }, 1900);
    });
  }

  stepCards.forEach((card, i) => {
    card.addEventListener('click', () => {
      stopPlayback();
      renderStep(i);
    });
    card.addEventListener('keydown', (e) => {
      if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault();
        stopPlayback();
        renderStep(i);
      }
    });
  });

  if (prevBtn) prevBtn.addEventListener('click', () => { stopPlayback(); renderStep(activeStep - 1); });
  if (nextBtn) nextBtn.addEventListener('click', () => { stopPlayback(); renderStep(activeStep + 1); });
  if (resetBtn) resetBtn.addEventListener('click', () => { stopPlayback(); renderStep(0); });
})();

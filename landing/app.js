(() => {
  const menuToggle = document.getElementById('menu-toggle');
  const mobileNav = document.getElementById('mobile-nav');
  if (menuToggle && mobileNav) {
    menuToggle.addEventListener('click', () => {
      const open = mobileNav.classList.toggle('open');
      menuToggle.setAttribute('aria-expanded', String(open));
    });
  }

  const stepCards = Array.from(document.querySelectorAll('#wf-steps .step-card'));
  const statusEl = document.getElementById('wf-status');
  const playBtn = document.getElementById('wf-play');
  const prevBtn = document.getElementById('wf-prev');
  const nextBtn = document.getElementById('wf-next');
  const resetBtn = document.getElementById('wf-reset');

  const stepNames = [
    'Captured at Sunday service',
    '48-hour clock starts',
    'Outcome logged honestly',
    'Thursday visit or exception'
  ];

  let activeStep = 0;
  let timer = null;

  function renderStep(idx) {
    activeStep = Math.max(0, Math.min(stepCards.length - 1, idx));
    stepCards.forEach((card, i) => {
      card.classList.toggle('active', i === activeStep);
    });
    if (statusEl) {
      statusEl.textContent = `Showing Step ${activeStep + 1} of ${stepCards.length}: ${stepNames[activeStep]}.`;
    }
  }

  function stopPlayback() {
    if (timer) {
      clearInterval(timer);
      timer = null;
      if (playBtn) playBtn.textContent = 'Play sequence';
    }
  }

  if (playBtn) {
    playBtn.addEventListener('click', () => {
      if (timer) {
        stopPlayback();
        return;
      }
      playBtn.textContent = 'Pause sequence';
      timer = setInterval(() => {
        if (activeStep >= stepCards.length - 1) {
          stopPlayback();
        } else {
          renderStep(activeStep + 1);
        }
      }, 1800);
    });
  }

  if (prevBtn) prevBtn.addEventListener('click', () => { stopPlayback(); renderStep(activeStep - 1); });
  if (nextBtn) nextBtn.addEventListener('click', () => { stopPlayback(); renderStep(activeStep + 1); });
  if (resetBtn) resetBtn.addEventListener('click', () => { stopPlayback(); renderStep(0); });

  const branchSamples = {
    all: {
      badge: 'All permitted branches · Last 7 days',
      att: '312 unique attendees',
      attNote: 'Plus 24 anonymous headcount · 1 branch attendance not yet finalised (disclosed in completeness).',
      fin: 'GHS 18,450.00 net',
      finNote: 'Internal branch transfers eliminated · Reconciled through Sunday.'
    },
    accra: {
      badge: 'Accra Central · Last 7 days',
      att: '214 unique attendees',
      attNote: 'Plus 16 anonymous headcount · Attendance finalised by Volunteer Efua.',
      fin: 'GHS 13,200.00 net',
      finNote: 'Cash, Ecobank & MTN MoMo reconciled through Sunday.'
    },
    kumasi: {
      badge: 'Kumasi Branch · Last 7 days',
      att: '98 unique attendees',
      attNote: 'Plus 8 anonymous headcount · Midweek Bible study attendance pending.',
      fin: 'GHS 5,250.00 net',
      finNote: 'Includes GHS 1,000.00 branch transfer excluded from whole-church external income.'
    }
  };

  const branchBtns = Array.from(document.querySelectorAll('.branch-btn'));
  branchBtns.forEach((btn) => {
    btn.addEventListener('click', () => {
      const key = btn.getAttribute('data-branch') || 'all';
      const data = branchSamples[key];
      if (!data) return;
      branchBtns.forEach((b) => {
        b.classList.toggle('btn-primary', b === btn);
        b.classList.toggle('btn-secondary', b !== btn);
      });
      document.getElementById('branch-scope-badge').textContent = data.badge;
      document.getElementById('branch-attendance-val').textContent = data.att;
      document.getElementById('branch-attendance-note').textContent = data.attNote;
      document.getElementById('branch-finance-val').textContent = data.fin;
      document.getElementById('branch-finance-note').textContent = data.finNote;
    });
  });
})();

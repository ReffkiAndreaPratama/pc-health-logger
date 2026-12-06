/* PC Health - logika & grafik canvas */
(function () {
  'use strict';

  const state = { metrics: [], range: 240 };
  const $ = (sel) => document.querySelector(sel);

  async function load() {
    try {
      const res = await fetch('/api/metrics', { cache: 'no-store' });
      if (!res.ok) throw new Error('HTTP ' + res.status);
      const data = await res.json();
      state.metrics = data.metrics || [];
      $('#connLed').className = 'led on';
      renderStats();
      drawChart();
    } catch (err) {
      $('#connLed').className = 'led';
      $('#connLed').style.background = 'var(--red)';
    }
  }

  function renderStats() {
    const all = state.metrics;
    if (!all.length) return;
    const last = all[all.length - 1];
    $('#cpuValue').innerHTML = Math.round(last.cpu) + '<small>%</small>';
    $('#ramValue').innerHTML = Math.round(last.ram) + '<small>%</small>';
    $('#diskValue').innerHTML = last.diskFreeGb.toFixed(1) + '<small>GB</small>';
    $('#countValue').textContent = all.length;
    $('#emptyNote').hidden = true;
    $('#rangeHint').textContent = 'Sampel terakhir: ' + last.t;
  }

  function drawChart() {
    const canvas = $('#chart');
    const ctx = canvas.getContext('2d');
    const dpr = window.devicePixelRatio || 1;
    const cssWidth = canvas.clientWidth || 800;
    const cssHeight = 260;
    canvas.width = Math.round(cssWidth * dpr);
    canvas.height = Math.round(cssHeight * dpr);
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, cssWidth, cssHeight);

    const data = state.metrics.slice(-state.range);
    $('#emptyNote').hidden = data.length > 0;
    if (!data.length) return;

    const padL = 40, padR = 12, padT = 14, padB = 26;
    const w = cssWidth - padL - padR;
    const h = cssHeight - padT - padB;

    // grid
    ctx.strokeStyle = 'rgba(19,19,19,.12)';
    ctx.fillStyle = 'rgba(19,19,19,.55)';
    ctx.font = '10px Consolas, monospace';
    ctx.lineWidth = 1;
    for (let p = 0; p <= 100; p += 25) {
      const y = padT + h - (p / 100) * h;
      ctx.beginPath();
      ctx.moveTo(padL, y);
      ctx.lineTo(padL + w, y);
      ctx.stroke();
      ctx.fillText(p + '%', 6, y + 3);
    }

    function line(key, color) {
      ctx.strokeStyle = color;
      ctx.lineWidth = 2;
      ctx.beginPath();
      data.forEach((m, i) => {
        const x = padL + (i / Math.max(1, data.length - 1)) * w;
        const y = padT + h - (Math.min(100, Math.max(0, m[key])) / 100) * h;
        if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
      });
      ctx.stroke();
    }

    line('cpu', '#e74c3c');
    line('ram', '#3498db');

    // label waktu awal & akhir
    ctx.fillStyle = 'rgba(19,19,19,.55)';
    ctx.font = '10px Consolas, monospace';
    const first = data[0].t.slice(11, 16);
    const last = data[data.length - 1].t.slice(11, 16);
    ctx.fillText(first, padL, cssHeight - 8);
    ctx.fillText(last, padL + w - 32, cssHeight - 8);
  }

  $('#rangeSelect').addEventListener('change', (e) => {
    state.range = Number(e.target.value);
    drawChart();
  });

  window.addEventListener('resize', drawChart);

  function tickClock() {
    const now = new Date();
    $('#clock').textContent = String(now.getHours()).padStart(2, '0') + ':' + String(now.getMinutes()).padStart(2, '0');
  }

  tickClock();
  setInterval(tickClock, 15000);
  load();
  setInterval(load, 5000);
})();

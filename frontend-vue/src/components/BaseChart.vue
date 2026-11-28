<script setup>
// Desenha UM gráfico com Chart.js (barra, linha ou rosca). Acompanha o modo escuro.
import { onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { Chart, registerables } from 'chart.js'

Chart.register(...registerables)

const props = defineProps({
  tipo: { type: String, default: 'bar' },       // 'bar' | 'line' | 'doughnut'
  rotulos: { type: Array, default: () => [] },
  valores: { type: Array, default: () => [] },
  titulo: { type: String, default: '' },
  horizontal: Boolean,
  moeda: Boolean                                 // formata o eixo e o tooltip como R$
})

const canvas = ref(null)
let grafico = null
let observador = null
let faixaCelular = null   // avisa quando a tela passa de celular para tablet (ou ao girar o aparelho)
const CORES = ['#2563eb', '#0ea5e9', '#14b8a6', '#f59e0b', '#8b5cf6', '#64748b']
const brl = (n) => Number(n).toLocaleString('pt-BR', { style: 'currency', currency: 'BRL', maximumFractionDigits: 0 })

function desenhar() {
  if (!canvas.value) return
  grafico?.destroy()
  const escuro = document.documentElement.classList.contains('dark')
  const texto = escuro ? '#cbd5e1' : '#475569'
  const grade = escuro ? 'rgba(255,255,255,0.08)' : 'rgba(15,23,42,0.08)'
  const rosca = props.tipo === 'doughnut'
  const formato = props.moeda ? (v) => brl(v) : (v) => Number(v).toLocaleString('pt-BR')
  // celular: fonte menor, rótulos longos cortados e legenda da rosca embaixo
  const pequeno = window.matchMedia('(max-width: 639px)').matches
  const fonte = { size: pequeno ? 11 : 12 }
  const curto = (r) => { const t = String(r); return pequeno && t.length > 14 ? t.slice(0, 13) + '…' : t }
  const rotuloEixo = function (v) { return curto(this.getLabelForValue(v)) }

  grafico = new Chart(canvas.value, {
    type: props.tipo,
    data: {
      labels: props.rotulos,
      datasets: [{
        label: props.titulo,
        data: props.valores,
        backgroundColor: rosca ? CORES : '#2563eb',
        borderColor: rosca ? (escuro ? '#131a2b' : '#ffffff') : '#2563eb',
        borderRadius: props.tipo === 'bar' ? 6 : 0,
        tension: 0.3
      }]
    },
    options: {
      locale: 'pt-BR',
      indexAxis: props.horizontal ? 'y' : 'x',
      responsive: true,
      maintainAspectRatio: false,
      plugins: {
        legend: { display: rosca, position: pequeno ? 'bottom' : 'top', labels: { color: texto, font: fonte, boxWidth: pequeno ? 12 : 40 } },
        tooltip: { callbacks: { label: (c) => ` ${c.dataset.label ? c.dataset.label + ': ' : ''}${formato(c.parsed.y ?? c.parsed.x ?? c.parsed)}` } }
      },
      scales: rosca ? {} : {
        x: { ticks: props.horizontal
          ? { color: texto, font: fonte, maxTicksLimit: pequeno ? 4 : 8, callback: (v) => formato(v) }   // eixo dos valores
          : { color: texto, font: fonte, maxRotation: 0, callback: rotuloEixo },                        // eixo das categorias
          grid: { color: grade } },
        y: { beginAtZero: true, ticks: props.horizontal
          ? { color: texto, font: fonte, autoSkip: false, callback: rotuloEixo }                         // categorias: mostra todas
          : { color: texto, font: fonte, maxTicksLimit: pequeno ? 5 : 8, callback: (v) => formato(v) }, // valores
          grid: { color: grade } }
      }
    }
  })
}

onMounted(() => {
  desenhar()
  // redesenha quando o modo escuro é ligado/desligado (a classe "dark" do <html> muda)
  observador = new MutationObserver(desenhar)
  observador.observe(document.documentElement, { attributes: true, attributeFilter: ['class'] })
  faixaCelular = window.matchMedia('(max-width: 639px)')
  faixaCelular.addEventListener('change', desenhar)
})
watch(() => [props.rotulos, props.valores], desenhar)
onBeforeUnmount(() => { observador?.disconnect(); faixaCelular?.removeEventListener('change', desenhar); grafico?.destroy() })
</script>

<template>
  <div class="h-60 sm:h-72"><canvas ref="canvas"></canvas></div>
</template>
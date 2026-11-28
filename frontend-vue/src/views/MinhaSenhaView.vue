<script setup>
import { reactive, ref } from 'vue'
import { useAuthStore } from '@/stores/auth'
import { mensagemErro } from '@/services/api'

const auth = useAuthStore()

const f = reactive({ atual: '', nova: '', confirmar: '' })
const erro = ref('')
const ok = ref(false)
const carregando = ref(false)

// mesma regra do cadastro e do servidor: 8 a 72 caracteres, com letras e números
const forte = (s) => /^(?=.*[A-Za-z])(?=.*\d).{8,72}$/.test(s)

async function salvar() {
  erro.value = ''
  ok.value = false
  if (!f.atual) return (erro.value = 'Informe a senha atual.')
  if (!forte(f.nova)) return (erro.value = 'A nova senha deve ter de 8 a 72 caracteres, com letras e números.')
  if (f.nova !== f.confirmar) return (erro.value = 'A confirmação não é igual à nova senha.')
  if (f.nova === f.atual) return (erro.value = 'A nova senha deve ser diferente da atual.')
  carregando.value = true
  try {
    await auth.alterarSenha(f.atual, f.nova)
    ok.value = true
    f.atual = f.nova = f.confirmar = ''
  } catch (e) {
    erro.value = mensagemErro(e, 'Não foi possível alterar a senha.')
  } finally {
    carregando.value = false
  }
}
</script>

<template>
  <div class="mx-auto max-w-md">
    <h1 class="text-2xl font-bold text-ink-900 dark:text-white sm:text-3xl">Minha senha</h1>
    <p class="mt-1 text-slate-500 dark:text-slate-400">Informe a senha atual e escolha uma nova.</p>

    <form class="card mt-6 space-y-4" novalidate @submit.prevent="salvar">
      <div>
        <label class="label" for="atual">Senha atual</label>
        <input id="atual" v-model="f.atual" type="password" class="input" autocomplete="current-password" required />
      </div>
      <div>
        <label class="label" for="nova">Nova senha</label>
        <input id="nova" v-model="f.nova" type="password" class="input" autocomplete="new-password" required />
        <p class="mt-1 text-xs text-slate-500 dark:text-slate-400">De 8 a 72 caracteres, com letras e números.</p>
      </div>
      <div>
        <label class="label" for="confirmar">Confirmar nova senha</label>
        <input id="confirmar" v-model="f.confirmar" type="password" class="input" autocomplete="new-password" required />
      </div>
      <p v-if="erro" class="rounded-xl bg-red-50 px-4 py-3 text-sm text-red-700 dark:bg-red-950/40 dark:text-red-300" role="alert">{{ erro }}</p>
      <p v-if="ok" class="rounded-xl bg-emerald-50 px-4 py-3 text-sm text-emerald-700 dark:bg-emerald-950/40 dark:text-emerald-300" role="status">Senha alterada com sucesso.</p>
      <button class="btn-primary w-full" :disabled="carregando">{{ carregando ? 'Salvando...' : 'Salvar nova senha' }}</button>
    </form>
  </div>
</template>
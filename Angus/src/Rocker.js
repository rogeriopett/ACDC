//Atualizacoes:
//2026.12.15 - Criado: chamadas ao Rocker, o agente de impressao local (aplicativo de bandeja, http://127.0.0.1:4000; VITE_ROCKER no .env
//             para outra porta). Usado pelo CaixaNfce (DANFCE na termica) e pelas Etiquetas (comandos direto na impressora).
//2026.12.15 - imprimirEtiquetasPPLB: etiquetas para embalagem/conferencia do pedido (op etiquetapplb de firenet/vendas e firenet/nfes).

import Api from './Api';

export const URL_ROCKER = import.meta.env.VITE_ROCKER || 'http://127.0.0.1:4000';

// fetch com tempo limite (o Rocker fora do ar nao pode travar a tela). Devolve o msg; erro = Error com a mensagem.
export async function chamarRocker(caminho, opcoes = {}, tempo = 2000) {
    const controle = new AbortController();
    const relogio = setTimeout(() => controle.abort(), tempo);
    try {
        const resposta = await fetch(URL_ROCKER + caminho, { ...opcoes, signal: controle.signal });
        const dados = await resposta.json();
        if (dados.erro === 'S') throw new Error(dados.msg);
        return dados.msg;
    } finally {
        clearTimeout(relogio);
    }
}

// o Rocker esta rodando nesta maquina?
export async function rockerAtivo() {
    try {
        await chamarRocker('/status');
        return true;
    } catch {
        return false;
    }
}

// texto com as tags do ACBrPosPrinter (DANFCE) na impressora termica.
export function imprimirTextoRocker(texto, copias = 1) {
    return chamarRocker('/imprimir', { method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ texto, copias }) }, 30000);
}

// comandos da impressora de etiquetas (PPLA/PPLB/EPL...), mandados direto na porta.
export function imprimirBrutoRocker(conteudo, copias = 1) {
    return chamarRocker('/bruto', { method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ conteudo, copias }) }, 30000);
}

// etiquetas da impressora de etiquetas do pedido de venda (menu Imprimir do FormVendas/FormNfe do Firenet): o Phill monta o
// conteudo (op etiquetapplb, uma etiqueta por volume na embalagem) e o Rocker manda cada uma para a porta das etiquetas.
// campos = { empresa, VED_CODIGO ou NFE_CODIGO, TIPO }. Erro da API = throw response (tratarCatch); Rocker fora = Error.
export async function imprimirEtiquetasPPLB(endpoint, campos) {
    if (!await rockerAtivo())
        throw new Error('O Rocker (agente de impressão) não está rodando neste computador. Abra o Rocker e tente de novo.');
    const formData = new FormData();
    formData.set('op', 'etiquetapplb');
    Object.entries(campos).forEach(([campo, valor]) => formData.set(campo, valor ?? ''));
    const response = await Api.post(endpoint, formData);
    if (response.data.erro === 'S') throw response;
    const etiquetas = response.data.msg.ETIQUETAS ?? [];
    for (const conteudo of etiquetas) await imprimirBrutoRocker(conteudo);
    return etiquetas.length;
}

//Atualizacoes:
//2026.11.28 - Criado: impressao dos relatorios FastReport do Phill (op=relatorio, PDF em base64) nas telas de cadastro.
import { useContext } from 'react';

import { PettMensagem } from 'pett-componentes';

import Api from '../Api';
import { AuthContext } from '../Contextos/Auth';
import { pdfViewer, tratarCatch } from '../Funcoes';

// Gera o relatorio da rota (ex.: 'firenet/convenios') e abre o PDF.
// campos: filtros/opcoes extras enviados junto (ex.: { ordem: 'codigo' }); localErro: rotulo do log de erro.
export const useRelatorio = (url, localErro) => {
    const { logout, empresaSelecionada } = useContext(AuthContext);

    async function imprimir(campos = {}) {
        const formData = new FormData();
        formData.set('op', 'relatorio');
        formData.set('empresa', empresaSelecionada.value);
        Object.entries(campos).forEach(([campo, valor]) => formData.set(campo, valor ?? ''));
        PettMensagem.carregando('Processando...', 'Gerando o relatório...');
        try {
            const response = await Api.post(url, formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            pdfViewer(response.data.msg);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch(localErro, error, logout);
        }
    }

    return { imprimir };
};

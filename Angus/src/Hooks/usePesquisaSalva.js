//Atualizacoes:
//2026.12.17 - Criado: ultima pesquisa de cada localizador, por usuario e empresa (rota firenet/pesquisas, tabela SQLS da base da empresa).
//2026.12.17 - Usado tambem nas telas com listagem; a pesquisa vazia pode ser uma funcao (periodo calculado na hora).
//2026.12.17 - carregarPesquisa repetida durante a leitura espera a mesma leitura (antes devolvia a pesquisa padrao e a tela listava duas
//             vezes, com o padrao e com a salva; acontecia com o StrictMode, que roda o efeito de abertura duas vezes).
import { useCallback, useContext, useEffect, useRef, useState } from 'react';

import Api from '../Api';
import { AuthContext } from '../Contextos/Auth';

// nome: nome do localizador (ClientesLoc); vazio: a pesquisa em branco, com as chaves dos campos da tela;
// ignorar: chaves que nao sao lidas nem gravadas (ficam sempre com o valor do vazio).
// Uso: carregarPesquisa() ao abrir o modal (le a ultima pesquisa uma vez e devolve os filtros para o listar) e
// gravarPesquisa(filtros) ao filtrar ou limpar. Erro na leitura ou na gravacao nao atrapalha a busca: fica so no console.
export const usePesquisaSalva = (nome, pesquisaVazia, ignorar = []) => {
    const { empresaSelecionada } = useContext(AuthContext);
    // a pesquisa vazia pode ser uma funcao (telas com periodo calculado na hora, ex.: mes atual).
    const [ vazio ] = useState(pesquisaVazia);
    const [ pesquisa, setPesquisa ] = useState(vazio);
    const pesquisaRef = useRef(vazio);
    const leituraRef = useRef(null); // a leitura da pesquisa salva (promise), feita uma vez so
    const gravadaRef = useRef(null);

    useEffect(() => { pesquisaRef.current = pesquisa; }, [pesquisa]);

    // so as chaves da tela, com texto (o que vier diferente disso fica com o valor do vazio).
    const daTela = useCallback((valores) => {
        const resultado = {};
        Object.keys(vazio).forEach((chave) => {
            const valor = valores?.[chave];
            resultado[chave] = (ignorar.includes(chave) || (typeof valor !== 'string' && typeof valor !== 'number')) ? vazio[chave] : String(valor);
        });
        return resultado;
        //eslint-disable-next-line
    }, []);

    const ler = useCallback(async () => {
        try {
            const formData = new FormData();
            formData.set('op', 'ler');
            formData.set('empresa', empresaSelecionada.value);
            formData.set('FORM', nome);
            const response = await Api.post('firenet/pesquisas', formData);
            if (response.data.erro === 'S') throw response;
            const lida = daTela(response.data.msg);
            gravadaRef.current = JSON.stringify(lida);
            pesquisaRef.current = lida;
            setPesquisa(lida);
            return lida;
        } catch (error) {
            console.log('usePesquisaSalva ler ' + nome, error);
            return pesquisaRef.current;
        }
    }, [nome, empresaSelecionada.value, daTela]);

    const carregarPesquisa = useCallback(() => {
        // chamada repetida (ex.: o StrictMode roda o efeito de abertura duas vezes): espera a mesma leitura, em vez de
        // devolver a pesquisa padrao enquanto a salva ainda nao chegou. Depois de lida, devolve a pesquisa atual da tela.
        if (leituraRef.current) return leituraRef.current.then(() => pesquisaRef.current);
        leituraRef.current = ler();
        return leituraRef.current;
    }, [ler]);

    const gravarPesquisa = useCallback(async (valores) => {
        const filtros = JSON.stringify(daTela(typeof valores === 'function' ? valores() : valores));
        if (filtros === gravadaRef.current) return;
        gravadaRef.current = filtros;
        try {
            const formData = new FormData();
            formData.set('op', 'gravar');
            formData.set('empresa', empresaSelecionada.value);
            formData.set('FORM', nome);
            formData.set('FILTROS', filtros);
            const response = await Api.post('firenet/pesquisas', formData);
            if (response.data.erro === 'S') throw response;
        } catch (error) {
            gravadaRef.current = null;
            console.log('usePesquisaSalva gravar ' + nome, error);
        }
    }, [nome, empresaSelecionada.value, daTela]);

    return { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa };
};

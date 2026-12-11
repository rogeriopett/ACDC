//Atualizacoes:
//2026.12.10 - Manda a empresa escolhida no /menu (os itens de modulos que a empresa nao tem habilitados ficam de fora) e carrega de novo ao trocar de empresa.
//2026.12.10 - Ignora a requisicao abortada pelo reload da troca de empresa (dava "Ocorreu uma falha nao identificada").
//2026.12.10 - Pagina inicial: telas (menu em lista), favoritos (USUARIOSFAVORITOS, ops favoritos/favoritar do /menu),
//             recentes (localStorage, por usuario) e a busca de telas (Ctrl+K, aberta pela BarraSuperior).
import { createContext, useState, useContext, useEffect, useMemo, useCallback } from 'react';
import { useLocation } from 'react-router-dom';

import Api from '../Api';
import { AuthContext } from './Auth';
import { tratarCatch } from '../Funcoes';

const MenuContext = createContext();

const MAX_RECENTES = 8;

/** Requisição abortada (o ComboEmpresas recarrega a página logo depois de trocar a empresa): não é erro. */
const abortada = (error) => error?.code === 'ECONNABORTED' || error?.code === 'ERR_CANCELED';

/** Menu (árvore) em lista: só os itens com link, com o grupo (item do 1º nível) e o tipo (1, U, A, G). */
function achatarMenu(itens, grupo = '', tipo = '') {
    const lista = [];
    (itens || []).forEach(item => {
        const filhos = item.MEN_FILHOS || [];
        const grupoItem = grupo || item.MEN_DESCRICAO;
        const tipoItem = tipo || item.MEN_TIPO || '1';
        if (filhos.length) {
            lista.push(...achatarMenu(filhos, grupoItem, tipoItem));
        } else if (item.MEN_LINK && item.MEN_LINK !== '-' && item.MEN_LINK !== '#') {
            lista.push({
                codigo: Number(item.MEN_CODIGO),
                descricao: item.MEN_DESCRICAO,
                link: item.MEN_LINK,
                target: item.MEN_TARGET || '_self',
                grupo: grupo || 'Outros',
                tipo: tipoItem,
                icone: item.ICONE || '',
            });
        }
    });
    return lista;
}

/** Tela da rota atual: o link igual ao caminho ou o mais longo que o contém (/nfes/10 → /nfes). */
function telaDoCaminho(telas, caminho) {
    let achou = null;
    telas.forEach(tela => {
        if (!tela.link.startsWith('/') || tela.link === '/') return;
        if ((caminho === tela.link || caminho.startsWith(tela.link + '/')) && (!achou || tela.link.length > achou.link.length)) achou = tela;
    });
    return achou;
}

function lerRecentes(chave) {
    try {
        const lista = JSON.parse(localStorage.getItem(chave) || '[]');
        return Array.isArray(lista) ? lista : [];
    } catch {
        return [];
    }
}

export const MenuProvider = ({ children }) => {
    const { logado, empresaSelecionada, usuario, logout } = useContext(AuthContext);
    const location = useLocation();
    const [ menuData, setMenuData ] = useState([]); // Dados da API
    const [ favoritos, setFavoritos ] = useState([]); // MEN_CODIGO dos favoritos do usuário
    const [ codigosRecentes, setCodigosRecentes ] = useState([]);
    const [ buscaAberta, setBuscaAberta ] = useState(false);
    const empresa = empresaSelecionada?.value || '';
    const chaveRecentes = 'recentes_' + (usuario?.login || '');

    useEffect(() => {
        if (!logado) { setMenuData([]); return; }

        let cancel = false;

        const carregar = async () => {
            const formData = new FormData();
            formData.set('op', 'menu');
            formData.set('tipo', 1);
            formData.set('empresa', empresa);
            try {
                const response = await Api.post('/menu', formData);
                if (cancel) return;
                if (response.data.erro === 'S') throw response;
                setMenuData(response.data.msg);
            } catch (error) {
                if (abortada(error)) return;
                if (!cancel) tratarCatch('Menu getMenu', error, null);
            }
        };
        carregar();

        return () => { cancel = true; };
    }, [logado, empresa]);

    //favoritos: são do usuário (valem para todas as empresas; a tela mostra só os que estão no menu da empresa).
    useEffect(() => {
        if (!logado) { setFavoritos([]); return; }

        let cancel = false;
        const carregar = async () => {
            const formData = new FormData();
            formData.set('op', 'favoritos');
            try {
                const response = await Api.post('/menu', formData);
                if (cancel) return;
                if (response.data.erro === 'S') throw response;
                setFavoritos((response.data.msg || []).map(Number));
            } catch (error) {
                if (abortada(error)) return;
                if (!cancel) tratarCatch('Menu favoritos', error, null);
            }
        };
        carregar();

        return () => { cancel = true; };
    }, [logado]);

    useEffect(() => {
        setCodigosRecentes(logado ? lerRecentes(chaveRecentes) : []);
    }, [logado, chaveRecentes]);

    const telas = useMemo(() => {
        const vistos = new Set();
        return achatarMenu(menuData).filter(tela => {
            if (vistos.has(tela.link)) return false; // o mesmo link em dois lugares do menu aparece uma vez só
            vistos.add(tela.link);
            return true;
        });
    }, [menuData]);

    //recentes: grava a tela a cada navegação (a mais recente primeiro).
    useEffect(() => {
        if (!logado || !telas.length) return;
        const tela = telaDoCaminho(telas, location.pathname);
        if (!tela) return;
        setCodigosRecentes(anteriores => {
            const lista = [tela.codigo, ...anteriores.filter(codigo => codigo !== tela.codigo)].slice(0, MAX_RECENTES);
            try { localStorage.setItem(chaveRecentes, JSON.stringify(lista)); } catch { /* sem localStorage: fica só na memória */ }
            return lista;
        });
    }, [location.pathname, telas, logado, chaveRecentes]);

    const recentes = useMemo(() =>
        codigosRecentes.map(codigo => telas.find(tela => tela.codigo === codigo)).filter(Boolean),
    [codigosRecentes, telas]);

    const alternarFavorito = useCallback(async (codigo) => {
        const marcar = !favoritos.includes(codigo);
        const formData = new FormData();
        formData.set('op', 'favoritar');
        formData.set('MEN_CODIGO', codigo);
        formData.set('FAVORITO', marcar ? 'S' : 'N');
        try {
            const response = await Api.post('/menu', formData);
            if (response.data.erro === 'S') throw response;
            setFavoritos((response.data.msg || []).map(Number));
        } catch (error) {
            tratarCatch('Menu favoritar', error, logout);
        }
    }, [favoritos, logout]);

    const abrirBusca = useCallback(() => setBuscaAberta(true), []);
    const fecharBusca = useCallback(() => setBuscaAberta(false), []);

    return (
        <MenuContext.Provider value={{ menuData, telas, favoritos, alternarFavorito, recentes, buscaAberta, abrirBusca, fecharBusca }}>
            {children}
        </MenuContext.Provider>
    );
};

export const useMenu = () => useContext(MenuContext);

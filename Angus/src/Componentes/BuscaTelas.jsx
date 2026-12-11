//Atualizacoes:
//2026.12.10 - Criado: busca de telas (Ctrl+K ou o botão da BarraSuperior/página inicial). Procura no menu da empresa, ↑/↓ escolhem e Enter abre.
//2026.12.10 - Icone so pelo MEN_ICONE do menu (saiu o mapa do IconesTelas.js).
import { useEffect, useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';

import { PettFieldSearch } from 'pett-componentes';
import { PettIcon } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useMenu } from '../Contextos/Menu';
import './BuscaTelas.css';

const MAX_RESULTADOS = 12;

/** Texto sem acentos e em minúsculas, para a busca. */
export const normalizar = (texto) => String(texto || '').normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();

/** Abre a tela: rota interna pelo React Router, link externo numa aba nova. */
export function abrirTela(tela, navigate) {
    if (/^https?:\/\//i.test(tela.link) || tela.target === '_blank') window.open(tela.link, tela.target || '_blank');
    else navigate(tela.link);
}

function BuscaTelas() {
    const { telas, recentes, favoritos, buscaAberta, fecharBusca } = useMenu();
    const navigate = useNavigate();
    const [ termo, setTermo ] = useState('');
    const [ ativo, setAtivo ] = useState(0);

    useEffect(() => {
        if (buscaAberta) { setTermo(''); setAtivo(0); }
    }, [buscaAberta]);

    //sem termo: recentes e favoritos; com termo: todas as palavras no nome ou no grupo, as que começam com o termo primeiro.
    const resultados = useMemo(() => {
        const palavras = normalizar(termo).split(/\s+/).filter(Boolean);
        if (!palavras.length) {
            const lista = [...recentes, ...telas.filter(tela => favoritos.includes(tela.codigo))];
            return lista.filter((tela, i) => lista.findIndex(t => t.codigo === tela.codigo) === i).slice(0, MAX_RESULTADOS);
        }
        return telas
            .filter(tela => {
                const texto = normalizar(tela.descricao + ' ' + tela.grupo);
                return palavras.every(palavra => texto.includes(palavra));
            })
            .sort((a, b) => {
                const pa = normalizar(a.descricao).startsWith(palavras[0]) ? 0 : 1;
                const pb = normalizar(b.descricao).startsWith(palavras[0]) ? 0 : 1;
                return pa - pb || a.descricao.localeCompare(b.descricao);
            })
            .slice(0, MAX_RESULTADOS);
    }, [termo, telas, recentes, favoritos]);

    useEffect(() => { setAtivo(0); }, [termo]);

    const abrir = (tela) => {
        if (!tela) return;
        fecharBusca();
        abrirTela(tela, navigate);
    };

    const teclas = (e) => {
        if (e.key === 'ArrowDown') { e.preventDefault(); setAtivo(i => Math.min(i + 1, resultados.length - 1)); }
        else if (e.key === 'ArrowUp') { e.preventDefault(); setAtivo(i => Math.max(i - 1, 0)); }
        else if (e.key === 'Enter') { e.preventDefault(); abrir(resultados[ativo]); }
    };

    return (
        <PettModal show={buscaAberta} onHide={fecharBusca} title="Ir para..." size="md" position="top">
            <PettFieldSearch name="termo" value={termo} onChange={setTermo} onKeyDown={teclas} placeholder="Nome da tela (ex.: boletos, nfe, clientes)" upper={false} autoFocus/>
            <div className="busca-telas-lista">
                {!termo && resultados.length > 0 && <div className="busca-telas-secao">Recentes e favoritos</div>}
                {resultados.map((tela, i) => (
                    <button type="button" key={tela.codigo} className={'busca-telas-item' + (i === ativo ? ' ativo' : '')}
                            onMouseEnter={() => setAtivo(i)} onClick={() => abrir(tela)}>
                        <PettIcon name={tela.icone || 'folder'} size="22"/>
                        <span className="busca-telas-nome">{tela.descricao}</span>
                        <span className="busca-telas-grupo">{tela.grupo}</span>
                    </button>
                ))}
                {termo && resultados.length === 0 && <div className="busca-telas-vazio">Nenhuma tela encontrada.</div>}
            </div>
            <div className="busca-telas-dica">↑ ↓ para escolher · Enter abre · Esc fecha · Ctrl+K abre esta busca de qualquer tela</div>
        </PettModal>
    );
}

export default BuscaTelas;

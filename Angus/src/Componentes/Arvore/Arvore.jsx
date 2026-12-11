//Atualizacoes:
//2026.12.08 - Criado: arvore generica (candidata ao pett-componentes). Linhas-guia, seta animada, abrir/fechar com animacao, selecao,
//             teclado (setas, Home/End, Enter/Espaco), filtro com destaque e expandirTodos/recolherTodos pelo ref.
//2026.12.08 - Item sem filhos sem a bolinha: o tracinho da linha-guia continua ate o texto.
//2026.12.08 - Classe com-icone no item: a linha vertical dos filhos sai do centro do icone do pai.
//2026.12.08 - O clique no item seleciona e abre/fecha (antes abria/fechava so pela seta ou com duplo clique).
import { forwardRef, useImperativeHandle, useMemo, useRef, useState } from 'react';

import { PettIcon } from 'pett-componentes';

import './Arvore.css';

/*
 * props:
 *   nos           [{ id, rotulo, descricao?, icone?, extra?, filhos?, desabilitado? }]
 *                   id: unico na arvore; icone: nome do PettIcon ou um elemento; extra: conteudo a direita (quantidade, badge...).
 *   selecionado   id do no selecionado (controlado).
 *   onSelecionar  (no) => void: clique, Enter ou Espaco.
 *   expandido     true (padrao): comeca tudo aberto; false: comeca tudo fechado.
 *   filtro        texto: mostra so os nos que contem o texto (no rotulo ou na descricao) e os pais deles, abertos e com o trecho destacado.
 *   contador      true (padrao): mostra a quantidade de filhos ao lado do rotulo.
 *   vazio         texto quando nao ha nos.
 *   altura        altura maxima (ex.: '50vh'); acima dela, rola.
 * ref: { expandirTodos(), recolherTodos(), expandir(id), recolher(id) }
 */
const Arvore = forwardRef(function Arvore(props, ref) {
    const { nos = [], selecionado, onSelecionar, expandido = true, filtro = '', contador = true, vazio = 'Nenhum item.', altura, className = '', style } = props;

    // ids dos nos com filhos (para o expandir/recolher todos e para o estado inicial).
    const comFilhos = useMemo(() => {
        const ids = [];
        const percorrer = (lista) => lista.forEach(no => { if (no.filhos?.length) { ids.push(no.id); percorrer(no.filhos); } });
        percorrer(nos);
        return ids;
    }, [nos]);

    const [ fechados, setFechados ] = useState(() => new Set(expandido ? [] : comFilhos));
    const [ foco, setFoco ] = useState(null);
    const lista = useRef(null);

    useImperativeHandle(ref, () => ({
        expandirTodos: () => setFechados(new Set()),
        recolherTodos: () => setFechados(new Set(comFilhos)),
        expandir: (id) => setFechados(prev => { const s = new Set(prev); s.delete(id); return s; }),
        recolher: (id) => setFechados(prev => new Set(prev).add(id)),
    }), [comFilhos]);

    // filtro: mantem o no que bate e os pais dele.
    const termo = filtro.trim().toLowerCase();
    const visiveis = useMemo(() => {
        if (!termo) return nos;
        const bate = (no) => String(no.rotulo ?? '').toLowerCase().includes(termo) || String(no.descricao ?? '').toLowerCase().includes(termo);
        const filtrar = (lista) => lista.reduce((acc, no) => {
            const filhos = filtrar(no.filhos ?? []);
            if (bate(no) || filhos.length) acc.push({ ...no, filhos });
            return acc;
        }, []);
        return filtrar(nos);
    }, [nos, termo]);

    const aberto = (no) => !!termo || !fechados.has(no.id);

    // os nos na ordem da tela (so os de pais abertos): o teclado anda por esta lista.
    const linhas = useMemo(() => {
        const r = [];
        const percorrer = (lista, pai) => lista.forEach(no => {
            r.push({ no, pai });
            if (no.filhos?.length && aberto(no)) percorrer(no.filhos, no);
        });
        percorrer(visiveis, null);
        return r;
        //eslint-disable-next-line
    }, [visiveis, fechados, termo]);

    function alternar(no) {
        if (!no.filhos?.length || termo) return;
        setFechados(prev => {
            const s = new Set(prev);
            if (s.has(no.id)) s.delete(no.id); else s.add(no.id);
            return s;
        });
    }

    function selecionar(no) {
        if (no.desabilitado) return;
        setFoco(no.id);
        onSelecionar?.(no);
    }

    function focar(id) {
        setFoco(id);
        requestAnimationFrame(() => lista.current?.querySelector(`[data-arvore-id="${CSS.escape(String(id))}"]`)?.scrollIntoView({ block: 'nearest' }));
    }

    function teclado(e) {
        if (!linhas.length) return;
        const atual = Math.max(0, linhas.findIndex(l => l.no.id === (foco ?? selecionado)));
        const { no, pai } = linhas[atual];
        const temFilhos = !!no.filhos?.length;
        switch (e.key) {
            case 'ArrowDown': focar(linhas[Math.min(atual + 1, linhas.length - 1)].no.id); break;
            case 'ArrowUp':   focar(linhas[Math.max(atual - 1, 0)].no.id); break;
            case 'Home':      focar(linhas[0].no.id); break;
            case 'End':       focar(linhas[linhas.length - 1].no.id); break;
            case 'ArrowRight':
                if (temFilhos && !aberto(no)) alternar(no);
                else if (temFilhos) focar(no.filhos[0].id);
                break;
            case 'ArrowLeft':
                if (temFilhos && aberto(no) && !termo) alternar(no);
                else if (pai) focar(pai.id);
                break;
            case 'Enter':
            case ' ':
                selecionar(no);
                break;
            default: return;
        }
        e.preventDefault();
    }

    function destacar(texto) {
        const t = String(texto ?? '');
        if (!termo) return t;
        const i = t.toLowerCase().indexOf(termo);
        if (i < 0) return t;
        return <>{t.slice(0, i)}<mark className="arvore-marca">{t.slice(i, i + termo.length)}</mark>{t.slice(i + termo.length)}</>;
    }

    function renderNo(no, nivel) {
        const temFilhos = !!no.filhos?.length;
        const abre = temFilhos && aberto(no);
        const classes = ['arvore-linha'];
        if (no.id === selecionado) classes.push('selecionado');
        if (no.id === foco) classes.push('foco');
        if (no.desabilitado) classes.push('desabilitado');
        return (
            <li key={no.id} role="treeitem" aria-level={nivel} aria-expanded={temFilhos ? abre : undefined} aria-selected={no.id === selecionado}
                className={'arvore-item' + (no.icone ? ' com-icone' : '')}>
                <div className={classes.join(' ')} data-arvore-id={no.id} onClick={() => { selecionar(no); if (!no.desabilitado) alternar(no); }}>
                    <span className={'arvore-seta' + (temFilhos ? '' : ' folha') + (abre ? ' aberta' : '')}>
                        {temFilhos
                            ? <svg viewBox="0 0 16 16" width="14" height="14" aria-hidden="true"><path d="M6 3.5 10.5 8 6 12.5" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round"/></svg>
                            : null}
                    </span>
                    {no.icone ? <span className="arvore-icone">{typeof no.icone === 'string' ? <PettIcon name={no.icone} size={18}/> : no.icone}</span> : null}
                    <span className="arvore-textos">
                        <span className="arvore-rotulo">{destacar(no.rotulo)}</span>
                        {no.descricao ? <span className="arvore-descricao">{destacar(no.descricao)}</span> : null}
                    </span>
                    {temFilhos && contador ? <span className="arvore-contador">{no.filhos.length}</span> : null}
                    {no.extra ? <span className="arvore-extra">{no.extra}</span> : null}
                </div>
                {temFilhos ? (
                    <div className={'arvore-filhos' + (abre ? ' aberto' : '')}>
                        <ul role="group">{no.filhos.map(f => renderNo(f, nivel + 1))}</ul>
                    </div>
                ) : null}
            </li>
        );
    }

    return (
        <div className={'arvore ' + className} style={{ maxHeight: altura, ...style }}>
            {visiveis.length === 0
                ? <div className="arvore-vazio">{termo ? 'Nenhum item encontrado.' : vazio}</div>
                : <ul role="tree" ref={lista} tabIndex={0} onKeyDown={teclado} className="arvore-raiz"
                    onFocus={() => { if (foco === null) setFoco(selecionado ?? linhas[0]?.no.id ?? null); }}>
                    {visiveis.map(no => renderNo(no, 1))}
                  </ul>}
        </div>
    );
});

export default Arvore;

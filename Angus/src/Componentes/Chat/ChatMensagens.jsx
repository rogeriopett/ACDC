//Atualizacoes:
//2026.12.02 - Criado: conversa no estilo do WhatsApp Web (baloes, separador por dia, status das enviadas, anexos e campo de envio).
//             Generico: candidato ao pett-componentes (PettChat).
//2026.12.03 - Respostas prontas: /atalho no inicio do campo (ou o botao) abre a lista; setas + Enter/Tab inserem o texto no campo.
//2026.12.07 - Campo de envio cresce com as linhas digitadas (ate 140px, depois rola); botoes com a variant accent e centralizados com o campo.
//2026.12.07 - Botoes de anexo e de envio redondos (prop redondo do PettButton).
import { useLayoutEffect, useRef, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettIcon } from 'pett-componentes';

import './Chat.css';

// mensagens: [{ id, enviada (true = da empresa, a direita), texto, dataHora (Date ou ISO), status, autor, anexo }]
//   status (so nas enviadas): P pendente, E enviada, R entregue, L lida, X erro.
//   anexo: { tipo: IMAGEM | FIGURINHA | AUDIO | VIDEO | DOCUMENTO | outro, nome, src (data: ou URL, depois de carregado), link, carregando }
// onAbrirAnexo(mensagem): pede o arquivo (sem src) ou abre a imagem/documento (com src).
// onEnviar(texto): promise; o campo so limpa se resolver true. onAnexar(arquivo): escolher arquivo (sem a prop, sem o botao).
// temAnteriores + carregarAnteriores(): botao "mensagens anteriores" no topo.
// desabilitado + aviso: troca o campo de envio pelo aviso (ex.: conversa de outro atendente).
// cabecalho: conteudo da barra de cima.
// respostas: [{ id, atalho, titulo, texto }] (respostas prontas; sem a prop, sem a lista e sem o botao).
//   O campo comecando com /termo (sem espacos) abre a lista filtrada pelo atalho ou pelo titulo e a resposta escolhida troca o /termo;
//   pelo botao, com texto no campo, a resposta vai para o fim do texto. Nada e enviado sem a vendedora mandar.
// prepararResposta(resposta): devolve o texto a inserir (ex.: trocar as variaveis); sem a prop, vai o texto da resposta.
const statusEnviada = {
    P: { texto: '◷', titulo: 'Enviando' },
    E: { texto: '✓', titulo: 'Enviada' },
    R: { texto: '✓✓', titulo: 'Entregue' },
    L: { texto: '✓✓', titulo: 'Lida', classe: 'lida' },
    X: { texto: '!', titulo: 'Erro no envio', classe: 'erro' },
};

const paraData = (valor) => (valor instanceof Date ? valor : new Date(valor));
const doisDigitos = (n) => String(n).padStart(2, '0');
const chaveDia = (d) => d.getFullYear() + '-' + doisDigitos(d.getMonth() + 1) + '-' + doisDigitos(d.getDate());

function rotuloDia(d) {
    const hoje = new Date();
    const ontem = new Date();
    ontem.setDate(hoje.getDate() - 1);
    if (chaveDia(d) === chaveDia(hoje)) return 'HOJE';
    if (chaveDia(d) === chaveDia(ontem)) return 'ONTEM';
    return doisDigitos(d.getDate()) + '/' + doisDigitos(d.getMonth() + 1) + '/' + d.getFullYear();
}

function Anexo({ mensagem, onAbrirAnexo }) {
    const { anexo } = mensagem;
    if (!anexo) return null;
    const abrir = () => onAbrirAnexo && onAbrirAnexo(mensagem);

    if (anexo.link) {
        return <a className="chat-anexo" href={anexo.link} target="_blank" rel="noreferrer"><PettIcon name="address_mono" size="20"/> {anexo.nome || 'Abrir'}</a>;
    }
    if (anexo.src && (anexo.tipo === 'IMAGEM' || anexo.tipo === 'FIGURINHA')) {
        return <img className={anexo.tipo === 'FIGURINHA' ? 'chat-figurinha' : 'chat-imagem'} src={anexo.src} alt={anexo.nome || 'Imagem'} onClick={abrir}/>;
    }
    if (anexo.src && anexo.tipo === 'AUDIO') return <audio className="chat-audio" controls src={anexo.src}/>;
    if (anexo.src && anexo.tipo === 'VIDEO') return <video className="chat-video" controls src={anexo.src}/>;

    const icones = { IMAGEM: 'full_image', FIGURINHA: 'full_image', AUDIO: 'microphone', VIDEO: 'play_circled', DOCUMENTO: 'download1' };
    const textos = { IMAGEM: 'Ver imagem', FIGURINHA: 'Ver figurinha', AUDIO: 'Ouvir áudio', VIDEO: 'Ver vídeo', DOCUMENTO: 'Baixar' };
    return (
        <button type="button" className="chat-anexo" onClick={abrir} disabled={anexo.carregando}>
            <PettIcon name={anexo.carregando ? 'loading_white' : (icones[anexo.tipo] ?? 'attach')} size="20" animado={anexo.carregando}/>
            <span>{anexo.tipo === 'DOCUMENTO' ? (anexo.nome || 'Documento') : (textos[anexo.tipo] ?? (anexo.nome || 'Abrir'))}</span>
        </button>
    );
}

function ChatMensagens(props) {
    const { mensagens = [], onEnviar, onAnexar, onAbrirAnexo, temAnteriores = false, carregarAnteriores, desabilitado = false, aviso, cabecalho, carregando = false,
        respostas = [], prepararResposta } = props;
    const [ texto, setTexto ] = useState('');
    const [ enviando, setEnviando ] = useState(false);
    // lista das respostas prontas: manual = aberta pelo botao; fechadaEm = texto em que o Esc fechou (reabre quando o texto muda).
    const [ manual, setManual ] = useState(false);
    const [ fechadaEm, setFechadaEm ] = useState(null);
    const [ indice, setIndice ] = useState(0);
    const lista = useRef(null);
    const corpo = useRef(null);
    const arquivo = useRef(null);
    const campo = useRef(null);
    const anterior = useRef({ primeiro: null, ultimo: null, altura: 0, noFim: true });

    // rolagem: mensagem nova desce para o fim (se ja estava no fim ou se e a primeira carga); pagina anterior mantem a posicao.
    useLayoutEffect(() => {
        const el = corpo.current;
        if (!el) return;
        const primeiro = mensagens.length ? mensagens[0].id : null;
        const ultimo = mensagens.length ? mensagens[mensagens.length - 1].id : null;
        const a = anterior.current;
        if (a.primeiro !== null && primeiro !== a.primeiro && ultimo === a.ultimo) {
            el.scrollTop = el.scrollHeight - a.altura + el.scrollTop;
        } else if (ultimo !== a.ultimo && (a.noFim || a.ultimo === null || !mensagens.some(m => m.id === a.ultimo))) {
            el.scrollTop = el.scrollHeight;
        }
        anterior.current = { ...a, primeiro, ultimo, altura: el.scrollHeight };
    }, [mensagens]);

    // campo de envio: altura acompanha o texto (Shift+Enter, quebra automatica, resposta pronta) ate o max-height do CSS.
    useLayoutEffect(() => {
        const el = campo.current;
        if (!el) return;
        el.style.height = 'auto';
        const maximo = parseFloat(getComputedStyle(el).maxHeight) || 140;
        const altura = el.scrollHeight + el.offsetHeight - el.clientHeight;
        el.style.height = Math.min(altura, maximo) + 'px';
        el.style.overflowY = altura > maximo ? 'auto' : 'hidden';
    }, [texto, desabilitado]);

    function rolou() {
        const el = corpo.current;
        anterior.current.noFim = el.scrollHeight - el.scrollTop - el.clientHeight < 80;
        anterior.current.altura = el.scrollHeight;
    }

    async function enviar() {
        if (!texto.trim() || enviando || !onEnviar) return;
        setEnviando(true);
        try {
            const ok = await onEnviar(texto);
            if (ok !== false) {
                setTexto('');
                anterior.current.noFim = true;
            }
        } finally {
            setEnviando(false);
            campo.current && campo.current.focus();
        }
    }

    // ###### RESPOSTAS PRONTAS ######
    const barra = /^\/(\S*)$/.exec(texto);
    const listaAberta = respostas.length > 0 && !desabilitado && (barra !== null || manual) && texto !== fechadaEm;
    const termo = barra ? barra[1].toLowerCase() : '';
    const filtradas = listaAberta
        ? respostas.filter(r => !termo || String(r.atalho ?? '').toLowerCase().startsWith(termo) || String(r.titulo ?? '').toLowerCase().includes(termo))
        : [];
    const selecionada = Math.min(indice, Math.max(filtradas.length - 1, 0));

    function digitou(e) {
        setTexto(e.target.value);
        setIndice(0);
    }

    function escolher(resposta) {
        const valor = prepararResposta ? prepararResposta(resposta) : resposta.texto;
        setTexto(prev => (/^\/\S*$/.test(prev) || !prev.trim()) ? valor : prev.replace(/\s+$/, '') + ' ' + valor);
        setManual(false);
        setIndice(0);
        setTimeout(() => {
            const el = campo.current;
            if (el) { el.focus(); el.setSelectionRange(el.value.length, el.value.length); }
        }, 0);
    }

    function abrirLista() {
        if (listaAberta) { setManual(false); setFechadaEm(texto); return; }
        setFechadaEm(null);
        setIndice(0);
        if (texto.trim()) setManual(true); else setTexto('/');
        campo.current && campo.current.focus();
    }

    function moverSelecao(novo) {
        setIndice(novo);
        const item = lista.current && lista.current.children[novo];
        if (item) item.scrollIntoView({ block: 'nearest' });
    }

    function teclou(e) {
        if (listaAberta) {
            if (e.key === 'Escape') { e.preventDefault(); setManual(false); setFechadaEm(texto); return; }
            if (filtradas.length > 0) {
                if (e.key === 'ArrowDown') { e.preventDefault(); moverSelecao((selecionada + 1) % filtradas.length); return; }
                if (e.key === 'ArrowUp') { e.preventDefault(); moverSelecao((selecionada - 1 + filtradas.length) % filtradas.length); return; }
                if ((e.key === 'Enter' && !e.shiftKey) || e.key === 'Tab') { e.preventDefault(); escolher(filtradas[selecionada]); return; }
            }
        }
        if (e.key === 'Enter' && !e.shiftKey) {
            e.preventDefault();
            enviar();
        }
    }

    function escolheu(e) {
        const f = e.target.files && e.target.files[0];
        e.target.value = '';
        if (f && onAnexar) onAnexar(f);
    }

    let diaAnterior = '';
    return (
        <div className="chat-conversa">
            {cabecalho ? <div className="chat-cabecalho">{cabecalho}</div> : null}

            <div className="chat-corpo" ref={corpo} onScroll={rolou}>
                {temAnteriores ? (
                    <div className="chat-centro">
                        <button type="button" className="chat-anteriores" onClick={carregarAnteriores}>Mensagens anteriores</button>
                    </div>
                ) : null}
                {carregando && mensagens.length === 0 ? <div className="chat-vazio">Carregando...</div> : null}
                {mensagens.map((m) => {
                    const d = paraData(m.dataHora);
                    const valida = !isNaN(d.getTime());
                    const dia = valida ? chaveDia(d) : '';
                    const separador = valida && dia !== diaAnterior;
                    if (valida) diaAnterior = dia;
                    const st = m.enviada ? statusEnviada[m.status] : null;
                    return (
                        <div key={m.id}>
                            {separador ? <div className="chat-centro"><span className="chat-dia">{rotuloDia(d)}</span></div> : null}
                            <div className={'chat-linha ' + (m.enviada ? 'direita' : 'esquerda')}>
                                <div className={'chat-balao ' + (m.enviada ? 'enviada' : 'recebida')}>
                                    {m.autor ? <div className="chat-autor">{m.autor}</div> : null}
                                    <Anexo mensagem={m} onAbrirAnexo={onAbrirAnexo}/>
                                    {m.texto ? <div className="chat-texto">{m.texto}</div> : null}
                                    <div className="chat-rodape">
                                        {valida ? doisDigitos(d.getHours()) + ':' + doisDigitos(d.getMinutes()) : ''}
                                        {st ? <span className={'chat-status ' + (st.classe ?? '')} title={st.titulo}>{st.texto}</span> : null}
                                    </div>
                                </div>
                            </div>
                        </div>
                    );
                })}
            </div>

            {desabilitado ? (
                <div className="chat-aviso">{aviso}</div>
            ) : (
                <div className="chat-envio">
                    {listaAberta ? (
                        <div className="chat-respostas" ref={lista} role="listbox">
                            {filtradas.length === 0 ? <div className="chat-respostas-vazio">Nenhuma resposta com "{termo}".</div> : null}
                            {filtradas.map((r, i) => (
                                <button type="button" key={r.id} role="option" aria-selected={i === selecionada}
                                    className={'chat-resposta' + (i === selecionada ? ' ativa' : '')}
                                    onMouseDown={(e) => e.preventDefault()} onMouseEnter={() => setIndice(i)} onClick={() => escolher(r)}>
                                    <span className="chat-resposta-atalho">/{r.atalho}</span>
                                    <span className="chat-resposta-titulo">{r.titulo}</span>
                                    <span className="chat-resposta-texto">{r.texto}</span>
                                </button>
                            ))}
                        </div>
                    ) : null}
                    {respostas.length > 0 ? (
                        <PettButton variant="accent" icone="flash_yellow" click={abrirLista} disabled={enviando}/>
                    ) : null}
                    {onAnexar ? <>
                        <input type="file" ref={arquivo} style={{ display: 'none' }} onChange={escolheu}/>
                        <PettButton variant="accent" redondo icone="attach" click={() => arquivo.current && arquivo.current.click()} disabled={enviando} icoSize={20} size="lg"/>
                    </> : null}
                    <textarea ref={campo} className="chat-campo" rows={1} value={texto}
                        placeholder={respostas.length > 0 ? 'Digite uma mensagem ou / para as respostas prontas' : 'Digite uma mensagem'}
                        onChange={digitou} onKeyDown={teclou} disabled={enviando}/>
                    <PettButton variant="accent" redondo icone={enviando ? 'loading_white' : 'paper_plane'} animado={enviando} click={enviar} disabled={enviando || !texto.trim()} icoSize={20} size="lg"/>
                </div>
            )}
        </div>
    );
}

export default ChatMensagens;

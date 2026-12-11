//Atualizacoes:
//2026.12.02 - Criada: atendimento pelo WhatsApp da empresa (rota firenet/atendimento do Phill), no estilo do WhatsApp Web. Um numero
//             para todas as vendedoras: quem assume primeiro fica com a conversa; numero sem cliente cai na fila.
//2026.12.02 - Abre pelo cliente (?cliente=, a partir de Clientes e Televendas; ?televendas= liga o que for enviado ao atendimento) e
//             Nova conversa com um numero (op iniciar, conferido na Evolution).
//2026.12.03 - Menu do botao Opcoes pela prop side="right" do PettButton (saiu a regra local do Atendimento.css).
//2026.12.03 - Respostas prontas (firenet/zaprespostas): / no campo ou o botao do raio; as variaveis sao trocadas ao inserir.
//2026.12.03 - Foto do perfil na lista e no cabecalho (ZAC_FOTO); as que faltam ou estao vencendo (FOTOATUALIZAR) sao pedidas pela op fotos.
//2026.12.04 - Aviso acima da tela quando o WhatsApp da empresa nao esta conectado (op situacao de firenet/whatsapp, a cada minuto),
//             com o botao Conectar (/whatsapp).
//2026.12.04 - Rodape padrao do sistema (Rodape), que faltava.
//2026.12.04 - Renomeado de Atendimento.jsx para Atendimentos.jsx (componente Atendimentos); rota /atendimentos (era /atendimento) e
//             Atendimento.css renomeado para Atendimentos.css.
//2026.12.07 - Rodape logo depois da ColunaCentral, antes dos modais e localizadores, como nas outras telas.
//2026.12.09 - Avisos no PettAlert do pacote (antes div com as classes alert do Bootstrap).
import { useCallback, useContext, useEffect, useRef, useState } from 'react';
import { useNavigate, useSearchParams } from 'react-router-dom';

import { PettAlert } from 'pett-componentes';
import { PettAvatar } from 'pett-componentes';
import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettChips } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldSearch } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettImageViewer } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, CLIENTES, VENDEDORES } from '../../Hooks/useLocalizar';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ChatLista from '../../Componentes/Chat/ChatLista';
import ChatMensagens from '../../Componentes/Chat/ChatMensagens';
import ColunaCentral from '../../Componentes/ColunaCentral';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import Rodape from '../../Componentes/Rodape';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { tratarCatch } from '../../Funcoes';
import './Atendimentos.css';

const ENDPOINT = 'firenet/atendimento';
const INTERVALO_CONVERSAS = 5000;
const INTERVALO_MENSAGENS = 3000;
const INTERVALO_WHATSAPP = 60000; // situacao da conexao do numero (aviso acima da tela).
const FOTOS_POR_VEZ = 10;              // o mesmo limite da op fotos do Phill.
const ESPERA_FOTO = 5 * 60 * 1000;     // a mesma conversa so e pedida de novo depois de 5 min (WhatsApp desconectado, por exemplo).
const mapaVendedores = { VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };
const mapaClientes = { CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const novaVazia = { NUMERO: '', CLIENTE: '', CLI_NOME: '', FONES: [] };

// 55 + DDD + numero -> +55 (41) 99999-9999.
const formatarNumero = (numero) => {
    const d = String(numero ?? '').replace(/\D/g, '');
    if (d.length === 13) return d.replace(/^(\d{2})(\d{2})(\d{5})(\d{4})$/, '+$1 ($2) $3-$4');
    if (d.length === 12) return d.replace(/^(\d{2})(\d{2})(\d{4})(\d{4})$/, '+$1 ($2) $3-$4');
    return numero ?? '';
};

const doisDigitos = (n) => String(n).padStart(2, '0');

// hora da ultima mensagem: HH:MM hoje, "Ontem" ou dd/mm/aa.
function horaLista(valor) {
    if (!valor) return '';
    const d = new Date(valor);
    if (isNaN(d.getTime())) return '';
    const hoje = new Date();
    const ontem = new Date();
    ontem.setDate(hoje.getDate() - 1);
    if (d.toDateString() === hoje.toDateString()) return doisDigitos(d.getHours()) + ':' + doisDigitos(d.getMinutes());
    if (d.toDateString() === ontem.toDateString()) return 'Ontem';
    return doisDigitos(d.getDate()) + '/' + doisDigitos(d.getMonth() + 1) + '/' + String(d.getFullYear()).slice(2);
}

const nomeConversa = (c) => c?.CLI_NOME || c?.ZAC_NOME || formatarNumero(c?.ZAC_NUMERO) || 'Contato';

// nome do cadastro (em maiusculas) para a mensagem: JOAO DA SILVA -> Joao da Silva. Nome com minusculas fica como esta.
const minusculas = ['da', 'das', 'de', 'do', 'dos', 'e'];
function nomeProprio(nome) {
    const texto = String(nome ?? '').trim();
    if (texto !== texto.toUpperCase()) return texto;
    return texto.toLowerCase().split(/\s+/)
        .map((p, i) => (i > 0 && minusculas.includes(p)) ? p : p.charAt(0).toUpperCase() + p.slice(1))
        .join(' ');
}

// junta a lista nova (pagina 1) com o que ja estava carregado das paginas seguintes.
function juntarConversas(novas, atuais, paginas) {
    if (paginas <= 1) return novas;
    const ids = new Set(novas.map(c => c.ZAC_CODIGO));
    return [ ...novas, ...atuais.filter(c => !ids.has(c.ZAC_CODIGO)) ];
}

function baixarArquivo(src, nome) {
    const a = document.createElement('a');
    a.href = src;
    a.download = nome || 'arquivo';
    document.body.appendChild(a);
    a.click();
    a.remove();
}

function Atendimentos() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const [ filtro, setFiltro ] = useState('ABERTAS');
    const [ pesquisa, setPesquisa ] = useState({ PESQUISA: '' });
    const [ conversas, setConversas ] = useState([]);
    const [ paginas, setPaginas ] = useState(1);
    const [ temMais, setTemMais ] = useState(false);
    const [ carregandoLista, setCarregandoLista ] = useState(false);
    const [ contadores, setContadores ] = useState({ FILA: 0, MINHAS: 0, NAOLIDAS: 0 });
    const [ meuVendedor, setMeuVendedor ] = useState(0);
    const [ atual, setAtual ] = useState(null);
    const [ mensagens, setMensagens ] = useState([]);
    const [ temAnteriores, setTemAnteriores ] = useState(false);
    const [ carregandoMensagens, setCarregandoMensagens ] = useState(false);
    const [ midias, setMidias ] = useState({});
    const [ imagem, setImagem ] = useState(null);
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showTransferir, setShowTransferir ] = useState(false);
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    const [ transferencia, setTransferencia ] = useState({ VENDEDOR: '', VEN_NOME: '' });
    // aberta a partir do cliente/televendas: { CLIENTE, CLI_NOME, TELEVENDAS }.
    const [ parametros ] = useSearchParams();
    const [ contexto, setContexto ] = useState(null);
    const [ showNova, setShowNova ] = useState(false);
    const [ nova, setNova ] = useState(novaVazia);
    const [ destinoClientesLoc, setDestinoClientesLoc ] = useState('vincular');
    const [ respostas, setRespostas ] = useState([]);
    const [ variaveis, setVariaveis ] = useState({});
    const [ whatsapp, setWhatsapp ] = useState(null); // { CONFIGURADO, ESTADO } da op situacao de firenet/whatsapp
    const navigate = useNavigate();

    // as consultas periodicas leem o estado atual pelas refs (o setInterval guarda o estado de quando foi criado).
    const estado = useRef({});
    estado.current = { filtro, pesquisa: pesquisa.PESQUISA, paginas, atual, mensagens };
    const ocupado = useRef({ conversas: false, mensagens: false, fotos: false });
    // ZAC_CODIGO -> quando a foto foi pedida (op fotos).
    const fotosPedidas = useRef(new Map());

    const chamar = useCallback(async (op, extras = {}, arquivo = null) => {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        for (const campo in extras) formData.set(campo, extras[campo] ?? '');
        if (arquivo) formData.append('ARQUIVO', arquivo, arquivo.name);
        const response = await Api.post(ENDPOINT, formData);
        if (response.data.erro === 'S') throw response;
        return response.data;
    }, [empresaSelecionada]);

    // ###### CONVERSAS ######

    async function listar(pagina = 1, filtroLista = filtro, textoPesquisa = pesquisa.PESQUISA) {
        setCarregandoLista(true);
        try {
            const data = await chamar('conversas', { FILTRO: filtroLista, PESQUISA: textoPesquisa, pagina });
            const lista = data.msg ?? [];
            setConversas(prev => pagina === 1 ? lista : [ ...prev, ...lista.filter(c => !prev.some(p => p.ZAC_CODIGO === c.ZAC_CODIGO)) ]);
            setPaginas(pagina);
            setTemMais(lista.length >= Number(data.rpp ?? 0) && lista.length > 0);
            setContadores(data.CONTADORES ?? { FILA: 0, MINHAS: 0, NAOLIDAS: 0 });
            setMeuVendedor(Number(data.VENDEDOR ?? 0));
        } catch (error) {
            tratarCatch('Atendimento conversas', error, logout);
        }
        setCarregandoLista(false);
    }

    async function atualizarConversas() {
        if (ocupado.current.conversas || document.hidden) return;
        ocupado.current.conversas = true;
        try {
            const e = estado.current;
            const data = await chamar('conversas', { FILTRO: e.filtro, PESQUISA: e.pesquisa, pagina: 1 });
            if (e.filtro !== estado.current.filtro || e.pesquisa !== estado.current.pesquisa) return;
            setConversas(prev => juntarConversas(data.msg ?? [], prev, estado.current.paginas));
            setContadores(data.CONTADORES ?? { FILA: 0, MINHAS: 0, NAOLIDAS: 0 });
            setMeuVendedor(Number(data.VENDEDOR ?? 0));
        } catch {
            // a consulta periodica nao mostra erro (a proxima tenta de novo).
        } finally {
            ocupado.current.conversas = false;
        }
    }

    useEffect(() => {
        listar(1, filtro, pesquisa.PESQUISA);
        //eslint-disable-next-line
    }, [filtro]);

    useEffect(() => {
        const id = setInterval(atualizarConversas, INTERVALO_CONVERSAS);
        return () => clearInterval(id);
        //eslint-disable-next-line
    }, []);

    // ###### SITUACAO DO WHATSAPP ######

    // consulta a conexao do numero da empresa ao abrir e a cada minuto (com a aba visivel); erro na consulta esconde o aviso.
    useEffect(() => {
        let ativo = true;
        async function consultar() {
            if (document.hidden) return;
            try {
                const formData = new FormData();
                formData.set('op', 'situacao');
                formData.set('empresa', empresaSelecionada.value);
                const response = await Api.post('firenet/whatsapp', formData);
                if (ativo) setWhatsapp(response.data.erro === 'N' ? response.data.msg : null);
            } catch {
                if (ativo) setWhatsapp(null);
            }
        }
        consultar();
        const id = setInterval(consultar, INTERVALO_WHATSAPP);
        return () => { ativo = false; clearInterval(id); };
    }, [empresaSelecionada]);

    const whatsappDesconectado = whatsapp !== null && whatsapp.ESTADO !== 'open';

    // ###### FOTOS ######

    // o Phill marca FOTOATUALIZAR nas conversas sem foto buscada ou com o link vencendo; pede essas, algumas por vez, e grava na lista.
    useEffect(() => {
        if (ocupado.current.fotos) return;
        const agora = Date.now();
        const pendentes = conversas
            .filter(c => c.FOTOATUALIZAR === 'S' && agora - (fotosPedidas.current.get(c.ZAC_CODIGO) ?? 0) > ESPERA_FOTO)
            .slice(0, FOTOS_POR_VEZ)
            .map(c => c.ZAC_CODIGO);
        if (pendentes.length === 0) return;
        pendentes.forEach(codigo => fotosPedidas.current.set(codigo, agora));
        ocupado.current.fotos = true;
        (async () => {
            try {
                const data = await chamar('fotos', { CODIGOS: pendentes.join(',') });
                const fotos = new Map((data.msg ?? []).map(f => [ f.ZAC_CODIGO, f.ZAC_FOTO ?? '' ]));
                if (fotos.size === 0) return;
                setConversas(prev => prev.map(c => fotos.has(c.ZAC_CODIGO) ? { ...c, ZAC_FOTO: fotos.get(c.ZAC_CODIGO), FOTOATUALIZAR: 'N' } : c));
                setAtual(prev => prev && fotos.has(prev.ZAC_CODIGO) ? { ...prev, ZAC_FOTO: fotos.get(prev.ZAC_CODIGO) } : prev);
            } catch {
                // sem a foto ficam as iniciais; a conversa e pedida de novo depois de ESPERA_FOTO.
            } finally {
                ocupado.current.fotos = false;
            }
        })();
    }, [conversas, chamar]);

    // ###### RESPOSTAS PRONTAS ######

    // as ativas (rota firenet/zaprespostas, op respostas, livre) e os valores de {vendedor} e {empresa}. Sem respostas, sem a lista.
    useEffect(() => {
        let ativo = true;
        (async () => {
            try {
                const formData = new FormData();
                formData.set('op', 'respostas');
                formData.set('empresa', empresaSelecionada.value);
                const response = await Api.post('firenet/zaprespostas', formData);
                if (response.data.erro === 'S') throw response;
                if (!ativo) return;
                setRespostas((response.data.msg ?? []).map(r => ({ id: r.ZAR_CODIGO, atalho: r.ZAR_ATALHO, titulo: r.ZAR_TITULO, texto: r.ZAR_TEXTO })));
                setVariaveis(response.data.VARIAVEIS ?? {});
            } catch {
                // sem as respostas prontas o atendimento continua funcionando.
            }
        })();
        return () => { ativo = false; };
    }, [empresaSelecionada]);

    // troca as variaveis do texto ({saudacao}, {nome}, {primeiro_nome}, {vendedor}, {empresa}); variavel desconhecida fica como esta.
    function prepararResposta(resposta) {
        const hora = new Date().getHours();
        const nome = atual?.CLI_NOME ? nomeProprio(atual.CLI_NOME) : (atual?.ZAC_NOME ?? '');
        const valores = {
            saudacao: hora < 12 ? 'Bom dia' : hora < 18 ? 'Boa tarde' : 'Boa noite',
            nome,
            primeiro_nome: nome.trim().split(/\s+/)[0] ?? '',
            vendedor: nomeProprio(variaveis.VENDEDOR ?? ''),
            empresa: variaveis.EMPRESA ?? '',
        };
        return String(resposta.texto ?? '').replace(/\{(\w+)\}/g, (original, variavel) => valores[variavel.toLowerCase()] ?? original);
    }

    function pesquisar(e) {
        if (e.key === 'Enter') listar(1, filtro, pesquisa.PESQUISA);
    }

    // ###### MENSAGENS ######

    function selecionarItem(item) {
        const conversa = conversas.find(c => c.ZAC_CODIGO === item.id);
        if (conversa) abrirConversa(conversa);
    }

    async function abrirConversa(conversa) {
        estado.current.atual = conversa;
        setAtual(conversa);
        setMensagens([]);
        setMidias({});
        setTemAnteriores(false);
        setConversas(prev => prev.map(c => c.ZAC_CODIGO === conversa.ZAC_CODIGO ? { ...c, ZAC_NAOLIDAS: 0 } : c));
        setCarregandoMensagens(true);
        try {
            const data = await chamar('mensagens', { ZAC_CODIGO: conversa.ZAC_CODIGO, LER: 'S' });
            if (estado.current.atual?.ZAC_CODIGO !== conversa.ZAC_CODIGO) return;
            setMensagens(data.msg.MENSAGENS ?? []);
            setTemAnteriores(data.msg.MAIS === 'S');
            setAtual(data.msg.CONVERSA);
        } catch (error) {
            tratarCatch('Atendimento mensagens', error, logout);
        }
        setCarregandoMensagens(false);
    }

    async function carregarAnteriores() {
        if (!atual || mensagens.length === 0) return;
        try {
            const data = await chamar('mensagens', { ZAC_CODIGO: atual.ZAC_CODIGO, ANTES: mensagens[0].ZAM_CODIGO });
            setMensagens(prev => [ ...(data.msg.MENSAGENS ?? []), ...prev ]);
            setTemAnteriores(data.msg.MAIS === 'S');
        } catch (error) {
            tratarCatch('Atendimento mensagens anteriores', error, logout);
        }
    }

    async function atualizarMensagens() {
        const e = estado.current;
        if (!e.atual || ocupado.current.mensagens || document.hidden) return;
        const ultimo = e.mensagens.length ? e.mensagens[e.mensagens.length - 1].ZAM_CODIGO : 0;
        if (!ultimo) return;
        ocupado.current.mensagens = true;
        try {
            const data = await chamar('mensagens', { ZAC_CODIGO: e.atual.ZAC_CODIGO, DEPOIS: ultimo, LER: 'S' });
            if (estado.current.atual?.ZAC_CODIGO !== e.atual.ZAC_CODIGO) return;
            const novas = data.msg.MENSAGENS ?? [];
            const status = {};
            (data.msg.STATUS ?? []).forEach(s => { status[s.ZAM_CODIGO] = s.ZAM_STATUS; });
            setMensagens(prev => {
                const lista = prev.map(m => (status[m.ZAM_CODIGO] && status[m.ZAM_CODIGO] !== m.ZAM_STATUS) ? { ...m, ZAM_STATUS: status[m.ZAM_CODIGO] } : m);
                novas.forEach(n => { if (!lista.some(m => m.ZAM_CODIGO === n.ZAM_CODIGO)) lista.push(n); });
                return lista;
            });
            setAtual(data.msg.CONVERSA);
        } catch {
            // tenta de novo na proxima.
        } finally {
            ocupado.current.mensagens = false;
        }
    }

    useEffect(() => {
        const id = setInterval(atualizarMensagens, INTERVALO_MENSAGENS);
        return () => clearInterval(id);
        //eslint-disable-next-line
    }, []);

    // depois de um envio ou de uma acao: atualiza a conversa (cabecalho e lista) e busca as mensagens novas.
    function aplicarConversa(conversa) {
        if (!conversa) return;
        setAtual(conversa);
        setConversas(prev => prev.map(c => c.ZAC_CODIGO === conversa.ZAC_CODIGO ? { ...c, ...conversa } : c));
    }

    async function enviar(texto) {
        try {
            const data = await chamar('enviar', { ZAC_CODIGO: atual.ZAC_CODIGO, MENSAGEM: texto, TELEVENDAS: televendasDaConversa() });
            aplicarConversa(data.msg);
            if (mensagens.length === 0) abrirConversa(data.msg); else await atualizarMensagens();
            return true;
        } catch (error) {
            tratarCatch('Atendimento enviar', error, logout);
            return false;
        }
    }

    async function anexar(arquivo) {
        if (arquivo.size > 16 * 1024 * 1024) { PettMensagem.aviso('Ooops!', 'O arquivo passa de 16 MB.'); return; }
        const confirmou = await PettMensagem.confirmar('Enviar arquivo?', 'Enviar ' + arquivo.name + ' para ' + nomeConversa(atual) + '?');
        if (!confirmou) return;
        PettMensagem.carregando('Processando...', 'Enviando o arquivo...');
        try {
            const data = await chamar('enviararquivo', { ZAC_CODIGO: atual.ZAC_CODIGO, MENSAGEM: '', TELEVENDAS: televendasDaConversa() }, arquivo);
            PettMensagem.fechar();
            aplicarConversa(data.msg);
            await atualizarMensagens();
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Atendimento enviararquivo', error, logout);
        }
    }

    async function abrirAnexo(item) {
        const m = mensagens.find(x => x.ZAM_CODIGO === item.id);
        if (!m) return;
        const carregada = midias[m.ZAM_CODIGO];
        if (carregada?.src) {
            if (m.ZAM_TIPO === 'IMAGEM' || m.ZAM_TIPO === 'FIGURINHA') setImagem(carregada.src);
            else baixarArquivo(carregada.src, m.ZAM_ARQUIVO);
            return;
        }
        setMidias(prev => ({ ...prev, [m.ZAM_CODIGO]: { carregando: true } }));
        try {
            const data = await chamar('midia', { ZAM_CODIGO: m.ZAM_CODIGO });
            const src = 'data:' + (data.msg.MIMETYPE || 'application/octet-stream') + ';base64,' + data.msg.BASE64;
            setMidias(prev => ({ ...prev, [m.ZAM_CODIGO]: { src } }));
            if (m.ZAM_TIPO === 'DOCUMENTO') baixarArquivo(src, data.msg.ARQUIVO || m.ZAM_ARQUIVO);
        } catch (error) {
            setMidias(prev => ({ ...prev, [m.ZAM_CODIGO]: undefined }));
            tratarCatch('Atendimento midia', error, logout);
        }
    }

    // ###### CLIENTE / NOVA CONVERSA ######

    // o atendimento do televendas so vale para as conversas do cliente dele.
    function televendasDaConversa() {
        if (!contexto?.TELEVENDAS || !atual) return '';
        return Number(atual.ZAC_CLIENTE) === Number(contexto.CLIENTE) ? contexto.TELEVENDAS : '';
    }

    // ?cliente=: abre a conversa mais recente do cliente; sem conversa, abre a Nova conversa com os telefones dele.
    useEffect(() => {
        const cliente = parametros.get('cliente');
        if (!cliente) return;
        (async () => {
            try {
                const data = await chamar('cliente', { CLIENTE: cliente });
                const dados = data.msg;
                setContexto({ CLIENTE: dados.CLI_CODIGO, CLI_NOME: dados.CLI_NOME, TELEVENDAS: parametros.get('televendas') ?? '' });
                const lista = dados.CONVERSAS ?? [];
                if (lista.length > 0) {
                    setConversas(prev => [ ...lista.filter(c => !prev.some(p => p.ZAC_CODIGO === c.ZAC_CODIGO)), ...prev ]);
                    abrirConversa(lista[0]);
                    if (lista.length > 1) PettMensagem.info('Conversas do cliente', dados.CLI_NOME + ' tem ' + lista.length + ' conversas (números diferentes). Abri a mais recente; as outras estão na lista.');
                } else {
                    abrirNova({ NUMERO: dados.FONES?.[0] ?? '', CLIENTE: dados.CLI_CODIGO, CLI_NOME: dados.CLI_NOME, FONES: dados.FONES ?? [] });
                }
            } catch (error) {
                tratarCatch('Atendimento cliente', error, logout);
            }
        })();
        //eslint-disable-next-line
    }, []);

    function abrirNova(inicial = novaVazia) {
        setNova({ ...novaVazia, ...inicial });
        setShowNova(true);
    }

    async function iniciar() {
        if (!nova.NUMERO) { PettMensagem.aviso('Ooops!', 'Informe o número com DDD.'); return; }
        PettMensagem.carregando('Processando...', 'Conferindo o número no WhatsApp...');
        try {
            const data = await chamar('iniciar', { NUMERO: nova.NUMERO, CLIENTE: nova.CLIENTE });
            PettMensagem.fechar();
            const conversa = data.msg;
            setShowNova(false);
            setConversas(prev => [ conversa, ...prev.filter(c => c.ZAC_CODIGO !== conversa.ZAC_CODIGO) ]);
            abrirConversa(conversa);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Atendimento iniciar', error, logout);
        }
    }

    function escolheuCliente(data) {
        setShowClientesLoc(false);
        if (!data.LOC) return;
        if (destinoClientesLoc === 'nova') {
            selecionar(data, setNova, mapaClientes);
            buscarFones(data.CLI_CODIGO);
        } else {
            acao('vincular', { CLIENTE: data.CLI_CODIGO }, 'Cliente vinculado.');
        }
    }

    // telefones do cliente escolhido na Nova conversa (para clicar e preencher o numero).
    async function buscarFones(cliente) {
        if (!cliente) { setNova(prev => ({ ...prev, FONES: [] })); return; }
        try {
            const data = await chamar('cliente', { CLIENTE: cliente });
            const fones = data.msg.FONES ?? [];
            setNova(prev => ({ ...prev, FONES: fones, NUMERO: prev.NUMERO || (fones[0] ?? '') }));
        } catch {
            setNova(prev => ({ ...prev, FONES: [] }));
        }
    }

    // ###### ACOES ######

    async function acao(op, extras = {}, sucesso = '') {
        try {
            const data = await chamar(op, { ZAC_CODIGO: atual.ZAC_CODIGO, ...extras });
            aplicarConversa(data.msg);
            if (sucesso) PettMensagem.sucesso('Yessss!', sucesso);
            atualizarConversas();
            return true;
        } catch (error) {
            tratarCatch('Atendimento ' + op, error, logout);
            return false;
        }
    }

    async function encerrar() {
        const confirmou = await PettMensagem.confirmar('Encerrar a conversa?', 'Se o contato mandar outra mensagem, a conversa volta para a fila.');
        if (confirmou) acao('encerrar', {}, 'Conversa encerrada.');
    }

    async function devolverFila() {
        const confirmou = await PettMensagem.confirmar('Devolver para a fila?', 'A conversa fica sem responsável, e qualquer pessoa pode assumir.');
        if (confirmou) acao('transferir', { VENDEDOR: 0 });
    }

    async function transferir() {
        if (!transferencia.VENDEDOR) { PettMensagem.aviso('Ooops!', 'Informe o vendedor.'); return; }
        if (await acao('transferir', { VENDEDOR: transferencia.VENDEDOR }, 'Conversa transferida para ' + transferencia.VEN_NOME + '.')) setShowTransferir(false);
    }

    async function desvincular() {
        const confirmou = await PettMensagem.confirmar('Tirar o cliente?', 'A conversa deixa de estar ligada a ' + (atual.CLI_NOME ?? 'este cliente') + '.');
        if (confirmou) acao('vincular', { CLIENTE: 0 });
    }

    // ###### TELA ######

    const itensLista = conversas.map(c => ({
        id: c.ZAC_CODIGO,
        titulo: nomeConversa(c),
        subtitulo: c.ZAC_ULTIMA ?? '',
        hora: horaLista(c.ZAC_DTULTIMA),
        naoLidas: Number(c.ZAC_NAOLIDAS ?? 0),
        foto: c.ZAC_FOTO,
        etiqueta: c.ZAC_STATUS === 'A' ? 'FILA' : c.ZAC_STATUS === 'F' ? 'ENCERRADA' : (c.VEN_NOME ?? ''),
        etiquetaCor: c.ZAC_STATUS === 'A' ? 'orange' : c.ZAC_STATUS === 'F' ? 'neutral' : (Number(c.ZAC_VENDEDOR) === meuVendedor ? 'green' : 'blue'),
    }));

    const itensMensagens = mensagens.map(m => {
        let anexo = null;
        if (m.ZAM_TIPO === 'LOCALIZACAO') {
            anexo = { link: 'https://www.google.com/maps?q=' + encodeURIComponent(m.ZAM_ARQUIVO ?? ''), nome: 'Ver no mapa' };
        } else if ([ 'IMAGEM', 'FIGURINHA', 'AUDIO', 'VIDEO', 'DOCUMENTO' ].includes(m.ZAM_TIPO)) {
            anexo = { tipo: m.ZAM_TIPO, nome: m.ZAM_ARQUIVO, ...(midias[m.ZAM_CODIGO] ?? {}) };
        }
        return {
            id: m.ZAM_CODIGO,
            enviada: m.ZAM_DIRECAO === 'S',
            texto: m.ZAM_TIPO === 'CONTATO' ? 'Contato: ' + (m.ZAM_TEXTO ?? '') : m.ZAM_TEXTO,
            dataHora: m.ZAM_DATAHORA,
            status: m.ZAM_STATUS,
            autor: m.ZAM_DIRECAO === 'S' ? (m.VEN_NOME || m.ZAM_USUARIO || 'Pelo celular') + (Number(m.ZAM_TELEVENDAS) > 0 ? ' · Televendas ' + m.ZAM_TELEVENDAS : '') : null,
            anexo,
        };
    });

    const emAtendimento = atual?.ZAC_STATUS === 'E';
    const deOutro = emAtendimento && meuVendedor > 0 && Number(atual?.ZAC_VENDEDOR) !== meuVendedor;
    const podeAssumir = atual && meuVendedor > 0 && !(emAtendimento && Number(atual.ZAC_VENDEDOR) === meuVendedor) && !deOutro;

    const opcoesFiltro = [
        { valor: 'ABERTAS', rotulo: 'Abertas' },
        { valor: 'FILA', rotulo: <>Fila {contadores.FILA > 0 ? <PettBadge variant="orange">{contadores.FILA}</PettBadge> : null}</> },
        { valor: 'MINHAS', rotulo: <>Minhas {contadores.MINHAS > 0 ? <PettBadge variant="green">{contadores.MINHAS}</PettBadge> : null}</>, disabled: meuVendedor === 0 },
        { valor: 'ENCERRADAS', rotulo: 'Encerradas' },
        { valor: 'TODAS', rotulo: 'Todas' },
    ];

    const menuOpcoes = atual ? [
        { rotulo: 'Transferir', onClick: () => { setTransferencia({ VENDEDOR: '', VEN_NOME: '' }); setShowTransferir(true); }, disabled: deOutro },
        { rotulo: 'Devolver para a fila', onClick: devolverFila, disabled: deOutro || atual.ZAC_STATUS === 'A' },
        { rotulo: 'Encerrar', onClick: encerrar, disabled: deOutro || atual.ZAC_STATUS === 'F' },
        { divisor: true },
        { rotulo: atual.ZAC_CLIENTE ? 'Trocar o cliente' : 'Vincular cliente', onClick: () => { setDestinoClientesLoc('vincular'); setShowClientesLoc(true); } },
        { rotulo: 'Tirar o cliente', onClick: desvincular, disabled: !atual.ZAC_CLIENTE },
        { divisor: true },
        { rotulo: 'Cadastro de respostas prontas', onClick: () => navigate('/respostasprontas') },
    ] : [];

    const detalhes = atual ? [
        formatarNumero(atual.ZAC_NUMERO),
        atual.ZAC_CLIENTE ? 'Cliente ' + atual.ZAC_CLIENTE : 'Sem cliente',
        atual.ZAC_STATUS === 'A' ? 'Na fila' : atual.ZAC_STATUS === 'F' ? 'Encerrada' : 'Com ' + (atual.VEN_NOME ?? ''),
        televendasDaConversa() ? 'Televendas ' + televendasDaConversa() : '',
    ].filter(Boolean).join(' · ') : '';

    const cabecalho = atual ? <>
        <PettButton icone="chevron_left" className="atendimento-voltar" click={() => setAtual(null)}/>
        <PettAvatar src={atual.ZAC_FOTO || null} nome={nomeConversa(atual)} size="md"/>
        <div className="atendimento-titulo">
            <div className="nome">{nomeConversa(atual)}{atual.CLI_NOME && atual.ZAC_NOME && atual.ZAC_NOME !== atual.CLI_NOME ? ' (' + atual.ZAC_NOME + ')' : ''}</div>
            <div className="detalhe">{detalhes}</div>
        </div>
        <PettButton caption="Assumir" icone="handshake" click={() => acao('assumir', {}, '')} condicional={podeAssumir}/>
        <PettButton caption="Opções" menu={menuOpcoes} side="right"/>
    </> : null;

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Atendimento WhatsApp" linkBack="/">
            <PettButton caption="Nova conversa" icone="plus" click={() => abrirNova()}/>
            <PettButton caption="Atualizar" icone="reset" click={() => listar(1)}/>
        </BarraOpcoes>

        <ColunaCentral left="false" right="false" className="container-fluid pt-2 pb-2">
            <PettIf condicional={whatsappDesconectado}>
                <PettAlert variant="orange" className="mb-2">
                    <div className="d-flex flex-wrap align-items-center gap-2">
                        <span className="flex-grow-1">
                            {whatsapp?.CONFIGURADO === 'N'
                                ? 'O WhatsApp não está configurado no servidor: as mensagens não serão enviadas nem recebidas.'
                                : 'O WhatsApp da empresa não está conectado: as mensagens não serão enviadas nem recebidas até conectar o número.'}
                        </span>
                        <PettIf condicional={whatsapp?.CONFIGURADO !== 'N'}>
                            <PettButton caption="Conectar" icone="enter_branco" click={() => navigate('/whatsapp')} variant="green"/>
                        </PettIf>
                    </div>
                </PettAlert>
            </PettIf>
            <div className={'atendimento' + (atual ? ' com-conversa' : '') + (whatsappDesconectado ? ' com-aviso' : '')}>
                <div className="atendimento-lateral">
                    <div className="atendimento-filtros">
                        <PettChips opcoes={opcoesFiltro} valor={filtro} onChange={setFiltro} rotulo="Filtrar conversas" className="mb-2"/>
                        <PettFieldSearch name="PESQUISA" value={pesquisa.PESQUISA} set={setPesquisa} onKeyDown={pesquisar} placeholder="Pesquisar nome ou número (Enter)"/>
                    </div>
                    <div className="atendimento-lista">
                        <ChatLista itens={itensLista} selecionado={atual?.ZAC_CODIGO} onSelecionar={selecionarItem}
                            temMais={temMais} carregarMais={() => { if (!carregandoLista) listar(paginas + 1); }} carregando={carregandoLista}
                            vazio={filtro === 'FILA' ? 'Nenhuma conversa na fila.' : 'Nenhuma conversa.'}/>
                    </div>
                </div>

                <div className="atendimento-principal">
                    {atual ? (
                        <ChatMensagens key={atual.ZAC_CODIGO} mensagens={itensMensagens} cabecalho={cabecalho} carregando={carregandoMensagens}
                            temAnteriores={temAnteriores} carregarAnteriores={carregarAnteriores}
                            onEnviar={enviar} onAnexar={anexar} onAbrirAnexo={abrirAnexo} respostas={respostas} prepararResposta={prepararResposta}
                            desabilitado={deOutro} aviso={'Conversa em atendimento por ' + (atual.VEN_NOME ?? 'outro vendedor') + '. Para responder, peça a transferência.'}/>
                    ) : (
                        <div className="atendimento-vazio">
                            <div>Escolha uma conversa.</div>
                            <div className="small">{meuVendedor === 0 ? 'Seu usuário não está ligado a um vendedor nesta empresa: você pode ver e responder, mas não assumir conversas.' : 'Quem assume primeiro fica com a conversa. Responder também assume.'}</div>
                        </div>
                    )}
                </div>
            </div>
        </ColunaCentral>
        <Rodape />

        <PettImageViewer imagens={imagem ? [ { src: imagem } ] : []} indice={imagem ? 0 : null} onClose={() => setImagem(null)}/>

        <PettModal show={showTransferir} title="Transferir conversa" fechar={false} size="md">
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-4" label="VENDEDOR" name="VENDEDOR" value={transferencia.VENDEDOR} set={setTransferencia} keyfilter="int"
                    onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setTransferencia, mapaVendedores)}/>
                <PettFieldText size="col-8" label="NOME VENDEDOR" name="VEN_NOME" value={transferencia.VEN_NOME} readOnly disabled/>
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Transferir" icone="exchange" click={transferir}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setShowTransferir(false)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={showNova} title="Nova conversa" fechar={false} size="md">
            <div className="row g-1 mb-1">
                <PettFieldText size="col-12" label="NÚMERO (COM DDD)" name="NUMERO" value={nova.NUMERO} set={setNova}/>
            </div>
            {nova.FONES.length > 0 ? (
                <div className="d-flex flex-wrap gap-1 mb-2">
                    {nova.FONES.map(f => <PettButton key={f} caption={f} icone="whatsapp" click={() => setNova(prev => ({ ...prev, NUMERO: f }))}/>)}
                </div>
            ) : null}
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-4" label="CLIENTE" name="CLIENTE" value={nova.CLIENTE} set={setNova} keyfilter="int"
                    onClick={() => { setDestinoClientesLoc('nova'); setShowClientesLoc(true); }}
                    onBlur={(e) => { localizar(CLIENTES, e.target.value, setNova, mapaClientes); buscarFones(e.target.value); }}/>
                <PettFieldText size="col-8" label="NOME CLIENTE" name="CLI_NOME" value={nova.CLI_NOME} readOnly disabled/>
            </div>
            <small className="text-muted">O número é conferido no WhatsApp. Se já existir conversa com ele, ela é aberta.</small>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Iniciar" icone="whatsapp" click={iniciar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setShowNova(false)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { selecionar(data, setTransferencia, mapaVendedores); setShowVendedoresLoc(false); }}/>
        <ClientesLoc showModal={showClientesLoc} onCloseModal={escolheuCliente}/>
    </>
}

export default Atendimentos;

//Atualizacoes:
//2026.12.11 - Criado: frente de caixa da NFC-e, rota /caixanfce (port do FormNfceCaixa e do FormNfcePagamento do Firenet; rota
//             firenet/caixanfce do Phill). O Caixa.jsx e o fluxo de caixa.
//             Tela cheia para teclado e leitor de codigo de barras (o leitor digita no campo do codigo; "3*codigo" informa a
//             quantidade). Teclas: F2 cliente/CPF, F3 localizar produto, F4 vendedor, F5 DAV, F6 cancelar item, F7 cancelar cupom,
//             F10 pagamento. O cupom em andamento fica no servidor: recarregar a pagina continua a venda. O DANFCE (PDF de 80 mm) e
//             impresso pelo navegador num iframe escondido (com o Chrome em --kiosk-printing, sai direto na impressora padrao).
//             Sem resposta da SEFAZ, o Phill entra em contingencia off-line sozinho e a tela avisa.
//2026.12.14 - F7 sem venda em andamento: cancela uma NFC-e autorizada (op cancelar de firenet/nfces, numero + justificativa; ja vem
//             com a ultima emitida neste caixa). Botao Contingencias no topo.
//2026.12.14 - Numero do cupom em andamento no topo. Valor pago x total comparado em centavos (a soma em ponto flutuante nao
//             fecha: 10,10 + 20,18 = 30,279999...).
//2026.12.14 - F1: CPF/CNPJ na nota (o keydown ja impede a ajuda do navegador).
//2026.12.15 - Grade dos itens com o PettMenuPop (Alterar CFOP e CST ICMS) e o modal de alteracao (op alteraritem).
//2026.12.15 - O menu do item abre tambem pelo botao direito na linha (rowContextMenu do PettGrid + PettMenuPop controlado). O botao
//             ⋮ ficou menor, para a linha ter a mesma altura de antes.
//2026.12.15 - Botao Reimprimir no topo: abre o NfcesLoc (FormNfceLoc do Firenet: NFC-e do mes, filtros de periodo, numero, cliente e
//             status) e imprime o DANFCE da escolhida.
//2026.12.15 - Impressao direta pelo Rocker (agente local em http://127.0.0.1:4000, VITE_ROCKER no .env para outra porta): o DANFCE vem
//             do Phill em texto com as tags do ACBrPosPrinter (op danfce, FORMATO=POS) e vai para a impressora termica sem a janela do
//             navegador. Sem o Rocker, ou se ele der erro, imprime o PDF pelo navegador, como antes.
//2026.12.15 - Chamadas ao Rocker no Rocker.js (as Etiquetas tambem usam).
//2026.12.15 - Itens do cupom numa lista de cartoes no lugar do PettGrid: numero do item, descricao com codigo/CFOP/CST embaixo, total em
//             destaque com quantidade x unitario, ultimo item realcado e rolagem automatica ate ele; cabecalho com itens e unidades.
//             Clique cancela o item e o botao direito abre o menu, como antes.
//2026.12.17 - Validade do certificado digital abaixo do botao Pagamento, fora do card (CERTIFICADOVALIDADE/CERTIFICADODIAS da op
//             status): laranja a 30 dias do vencimento, vermelho vencido ou sem certificado.
//2026.12.17 - Logo da empresa (obterLogoEmpresa da BarraSuperior) abaixo do CAIXA LIVRE, com ate 500 px; some ao iniciar a venda.
//2026.12.17 - F7 sem venda em andamento: escolhe a NFC-e no NfcesLoc (cupons do mes, mais recentes primeiro), como o Firenet; so a
//             finalizada segue para a justificativa (numero, cliente e valor so leitura).
import { useContext, useEffect, useRef, useState } from 'react';
import { useNavigate } from 'react-router-dom';

import { PettAlert } from 'pett-componentes';
import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettMenuPop } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, ICMS, NATUREZAS } from '../../Hooks/useLocalizar';
import { obterLogoEmpresa } from '../../Componentes/BarraSuperior';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import IcmsLoc from '../../Componentes/Localizadores/IcmsLoc';
import NaturezasLoc from '../../Componentes/Localizadores/NaturezasLoc';
import NfcesLoc from '../../Componentes/Localizadores/NfcesLoc';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { base64ParaBytes, formatarDataStr, formatarMoeda, formatarMoedaStr, tratarCatch } from '../../Funcoes';
import { imprimirTextoRocker, rockerAtivo } from '../../Rocker';
import './CaixaNfce.css';

const numero = (v) => Number(v) || 0;

// valores em centavos para comparar.
const centavos = (v) => Math.round(numero(v) * 100);

// "3*7891234567890" ou "1,5*123": quantidade e codigo.
function lerCodigo(texto) {
    const t = String(texto ?? '').trim();
    const i = t.indexOf('*');
    if (i < 0) return { codigo: t, quantidade: 1 };
    const quantidade = Number(t.slice(0, i).replace(',', '.')) || 1;
    return { codigo: t.slice(i + 1).trim(), quantidade };
}

// quantidade sem casas quando inteira (1, 12) e com ate 3 quando fracionada (1,5; 0,375).
const formatarQuantidade = (v) => numero(v).toLocaleString('pt-BR', { maximumFractionDigits: 3 });

const corSituacao ={ AUTORIZADA: 'green', OFFLINE: 'orange', CONTINGENCIA: 'red', PENDENTE: 'orange' };

const mapaIcms      = { NCI_CSTICMS: 'ICM_CODIGO', ICM_DESCRICAO: 'ICM_DESCRICAO' };
const mapaNaturezas = { NCI_CFOP: 'NAT_CODIGO', NAT_DESCRICAO: 'NAT_DESCRICAO' };

function CaixaNfce() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const navigate = useNavigate();
    const [ status, setStatus ] = useState({ PARAMETROS: {} });
    const [ cupom, setCupom ] = useState(null);
    const [ logoEmpresa, setLogoEmpresa ] = useState('');
    const [ entrada, setEntrada ] = useState({ CODIGO: '' });
    const [ chaveCampo, setChaveCampo ] = useState(0);        // muda para recriar o campo do codigo com o foco
    const [ ocupado, setOcupado ] = useState(false);
    const [ modal, setModal ] = useState('');                 // cliente, cpf, produto, vendedor, dav, item, pagamento, resultado, texto
    const [ davs, setDavs ] = useState([]);
    const [ formas, setFormas ] = useState([]);               // condicoes do cupom (CPG_CUPOM='S')

    // logo da empresa mostrada com o caixa livre (a mesma da barra superior).
    useEffect(() => {
        let ativo = true;
        obterLogoEmpresa(empresaSelecionada?.value).then((url) => { if (ativo) setLogoEmpresa(url); });
        return () => { ativo = false; };
    }, [empresaSelecionada?.value]);
    const [ valores, setValores ] = useState({});             // P_<CPG_CODIGO>: valor pago
    const [ ajuste, setAjuste ] = useState({ DESCONTO: 0, PERCENTUAL: '', ACRESCIMO: 0 });
    const [ cpf, setCpf ] = useState({ CPF: '' });
    const [ itemCancelar, setItemCancelar ] = useState({ SEQUENCIA: '' });
    const [ resultado, setResultado ] = useState(null);       // retorno do finalizar
    const [ texto, setTexto ] = useState(null);               // { titulo, texto }
    const [ cancelamento, setCancelamento ] = useState({ NFC_CODIGO: '', JUSTIFICATIVA: '' });
    const [ alterarItem, setAlterarItem ] = useState({});     // item no modal 'alterar-item' (CFOP e CST ICMS)
    const [ localizador, setLocalizador ] = useState('');     // 'icms' ou 'naturezas' aberto pelo modal 'alterar-item'
    const [ menuItem, setMenuItem ] = useState(null);         // item com o menu aberto (botao direito ou ⋮)
    const { localizar, selecionar } = useLocalizar();
    const [ rocker, setRocker ] = useState(false);            // o Rocker respondeu: imprime direto na termica
    const iframe = useRef(null);

    const itens = cupom?.ITENS ?? [];
    const ultimo = itens.length > 0 ? itens[itens.length - 1] : null;
    const quantidadeTotal = itens.reduce((soma, i) => soma + numero(i.NCI_QUANTIDADE), 0);
    const fimLista = useRef(null);
    const total = numero(cupom?.NFC_VALORTOTAL);
    const online = status.PARAMETROS?.ONLINE !== 'N';
    const homologacao = String(status.PARAMETROS?.PAR_TIPOAMBIENTENFCE ?? '').trim() === '2';

    const focar = () => setChaveCampo(k => k + 1);

    async function chamar(op, campos = {}, endpoint = 'firenet/caixanfce') {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        for (const c in campos) formData.set(c, campos[c] ?? '');
        const response = await Api.post(endpoint, formData);
        if (response.data.erro === 'S') throw response;
        return response.data.msg;
    }

    // chama a op mostrando a espera; erro vai para o tratarCatch e devolve null.
    async function executar(op, campos = {}, espera = '', endpoint = 'firenet/caixanfce') {
        setOcupado(true);
        if (espera) PettMensagem.carregando('Processando...', espera);
        try {
            const dados = await chamar(op, campos, endpoint);
            if (espera) PettMensagem.fechar();
            return dados;
        } catch (error) {
            if (espera) PettMensagem.fechar();
            tratarCatch('Caixa ' + op, error, logout);
            return null;
        } finally {
            setOcupado(false);
        }
    }

    async function carregarStatus() {
        const dados = await executar('status');
        if (!dados) return;
        setStatus(dados);
        setCupom(dados.CUPOM ?? null);
        focar();
    }

    useEffect(() => {
        carregarStatus();
        //eslint-disable-next-line
    },[empresaSelecionada.value]);

    async function verificarRocker() {
        const ativo = await rockerAtivo();
        setRocker(ativo);
        return ativo;
    }

    useEffect(() => {
        verificarRocker();
    },[]);

    // item novo: a lista rola ate o fim, para o ultimo ficar a vista.
    useEffect(() => {
        fimLista.current?.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
    },[itens.length]);

    // ###### VENDA ######

    async function incluirItem(codigoInformado) {
        const { codigo, quantidade } = lerCodigo(codigoInformado ?? entrada.CODIGO);
        if (!codigo || ocupado) return;
        const dados = await executar('item', { NFC_CODIGO: cupom?.NFC_CODIGO ?? 0, CODIGO: codigo, QUANTIDADE: quantidade });
        setEntrada({ CODIGO: '' });
        if (dados) setCupom(dados);
        focar();
    }

    async function cancelarItem(sequencia) {
        if (!cupom) return;
        if (!await PettMensagem.confirmar('Cancelar item', 'Cancelar o item ' + sequencia + '?')) return;
        const dados = await executar('cancelaritem', { NFC_CODIGO: cupom.NFC_CODIGO, SEQUENCIA: sequencia });
        if (dados) setCupom(dados);
        setModal('');
        focar();
    }

    function abrirAlterarItem(r) {
        setAlterarItem({ SEQUENCIA: r.NCI_SEQUENCIA, NCI_DESCRICAO: r.NCI_DESCRICAO, NCI_CFOP: r.NCI_CFOP ?? '', NAT_DESCRICAO: '',
            NCI_CSTICMS: r.NCI_CSTICMS ?? '', ICM_DESCRICAO: '' });
        setModal('alterar-item');
        // as descricoes vem dos cadastros.
        localizar(NATUREZAS, r.NCI_CFOP, setAlterarItem, mapaNaturezas);
        localizar(ICMS, r.NCI_CSTICMS, setAlterarItem, mapaIcms);
    }

    // alteraritem: CFOP e CST ICMS do item (o Phill recalcula o item e os totais e devolve o cupom).
    async function gravarItem() {
        if (String(alterarItem.NCI_CFOP ?? '').trim() === '') { PettMensagem.aviso('Ooops!', 'Informe a CFOP.'); return; }
        if (String(alterarItem.NCI_CSTICMS ?? '').trim() === '') { PettMensagem.aviso('Ooops!', 'Informe o CST ICMS.'); return; }
        const dados = await executar('alteraritem', { NFC_CODIGO: cupom.NFC_CODIGO, SEQUENCIA: alterarItem.SEQUENCIA,
            NCI_CFOP: alterarItem.NCI_CFOP, NCI_CSTICMS: alterarItem.NCI_CSTICMS });
        if (!dados) return;
        setCupom(dados);
        setModal('');
        focar();
    }

    // o clique no menu (e na folha, que e filha dele no React) nao chega na linha, que cancela o item.
    const colunaMenu = (r) => (
        <span onClick={(e) => e.stopPropagation()}>
            <PettMenuPop className="caixa-menupop" titulo={'Item ' + r.NCI_SEQUENCIA + ' - ' + (r.NCI_DESCRICAO ?? '')}
                aberto={menuItem?.NCI_SEQUENCIA === r.NCI_SEQUENCIA} onAbrir={() => setMenuItem(r)} onFechar={() => setMenuItem(null)} itens={[
                { rotulo: 'Alterar CFOP e CST ICMS', icone: 'pencil', onClick: () => abrirAlterarItem(r) },
                { rotulo: 'Cancelar item', icone: 'trash_can', perigo: true, onClick: () => cancelarItem(r.NCI_SEQUENCIA) },
            ]}/>
        </span>
    );

    async function cancelarCupom() {
        // sem venda em andamento: cancelamento de uma NFC-e ja autorizada, escolhida no localizador (NFC-e do mes, mais recentes
        // primeiro), como o CancelarCupom1Click do Firenet.
        if (!cupom) {
            setModal('localizar-cancelar');
            return;
        }
        if (!await PettMensagem.confirmar('Cancelar cupom', 'Cancelar o cupom ' + cupom.NFC_CODIGO + ' em andamento?' +
            (numero(cupom.NFC_VENDA) > 0 ? ' O DAV ' + cupom.NFC_VENDA + ' volta para aberto.' : ''))) return;
        const dados = await executar('cancelarcupom', { NFC_CODIGO: cupom.NFC_CODIGO });
        if (dados === null) return;
        setCupom(null);
        focar();
    }

    // NFC-e escolhida no localizador: so a finalizada pode ser cancelada; depois pede a justificativa.
    function escolherCancelar(d) {
        if (!d.LOC) { setModal(''); focar(); return; }
        if (d.NFC_STATUS !== 'F') {
            setModal('');
            PettMensagem.aviso('Ooops!', 'Somente cupons finalizados podem ser cancelados. A NFC-e ' + d.NFC_CODIGO + ' não está finalizada.');
            focar();
            return;
        }
        setCancelamento({ NFC_CODIGO: String(d.NFC_CODIGO), NFC_NOME: d.NFC_NOME ?? '', NFC_VALORTOTAL: d.NFC_VALORTOTAL, JUSTIFICATIVA: '' });
        setModal('cancelar-nfce');
    }

    // CancelarCupom1Click com a nota autorizada: evento na SEFAZ e o estorno (estoque, contas a receber e fluxo de caixa).
    async function cancelarNfce() {
        if (!(numero(cancelamento.NFC_CODIGO) > 0)) { PettMensagem.aviso('Ooops!', 'Informe o número da NFC-e.'); return; }
        if (String(cancelamento.JUSTIFICATIVA ?? '').trim().length < 15) { PettMensagem.aviso('Ooops!', 'A justificativa deve ter no mínimo 15 caracteres.'); return; }
        if (!await PettMensagem.confirmar('Cancelar NFC-e', 'Cancelar a NFC-e ' + cancelamento.NFC_CODIGO + ' na SEFAZ? O estoque volta e as contas a receber são canceladas.')) return;
        const dados = await executar('cancelar', { NFC_CODIGO: cancelamento.NFC_CODIGO, JUSTIFICATIVA: cancelamento.JUSTIFICATIVA }, 'Cancelando a NFC-e na SEFAZ...', 'firenet/nfces');
        if (!dados) return;
        setModal('');
        setTexto({ titulo: 'NFC-e ' + cancelamento.NFC_CODIGO + ' cancelada', texto: dados.LOG });
    }

    async function identificarCliente(campos) {
        const dados = await executar('cliente', { NFC_CODIGO: cupom?.NFC_CODIGO ?? 0, ...campos });
        if (dados) setCupom(dados);
        setModal('');
        focar();
    }

    async function identificarVendedor(codigo) {
        if (!cupom) { PettMensagem.aviso('Ooops!', 'Não existe venda em andamento.'); return; }
        const dados = await executar('vendedor', { NFC_CODIGO: cupom.NFC_CODIGO, VEN_CODIGO: codigo });
        if (dados) setCupom(dados);
        setModal('');
        focar();
    }

    async function abrirDavs() {
        if (cupom) { PettMensagem.aviso('Ooops!', 'Existe uma venda em andamento.'); return; }
        const dados = await executar('davs');
        if (!dados) return;
        if (dados.length === 0) { PettMensagem.info('DAV', 'Não existem DAVs em aberto.'); return; }
        setDavs(dados);
        setModal('dav');
    }

    async function carregarDav(dav) {
        setModal('');
        const dados = await executar('dav', { VED_CODIGO: dav.VED_CODIGO }, 'Carregando o DAV ' + dav.VED_CODIGO + '...');
        if (dados) {
            setCupom(dados);
            PettMensagem.sucesso('DAV carregado', 'Prossiga com o pagamento (F10).');
        }
        focar();
    }

    // ###### PAGAMENTO ######

    function preencherFormas(lista, totalCupom) {
        const v = {};
        const padrao = lista.find(f => f.CPG_PADRAO === 'S') ?? lista[0];
        lista.forEach(f => v['P_' + f.CPG_CODIGO] = f === padrao ? totalCupom : 0);
        setValores(v);
    }

    async function abrirPagamento() {
        if (!cupom || itens.length === 0) { PettMensagem.aviso('Ooops!', 'A venda não contém itens.'); return; }
        if (total <= 0) { PettMensagem.aviso('Ooops!', 'A venda está com valor zero.'); return; }
        let lista = formas;
        if (lista.length === 0) {
            lista = await executar('pagamentos') ?? [];
            setFormas(lista);
        }
        if (lista.length === 0) { PettMensagem.aviso('Ooops!', 'Nenhuma condição de pagamento está marcada para o cupom.'); return; }
        preencherFormas(lista, total);
        setAjuste({ DESCONTO: 0, PERCENTUAL: '', ACRESCIMO: 0 });
        setModal('pagamento');
    }

    async function aplicarAjuste(op) {
        const campos = op === 'desconto'
            ? (numero(ajuste.PERCENTUAL) > 0 ? { PERCENTUAL: ajuste.PERCENTUAL } : { VALOR: ajuste.DESCONTO })
            : { VALOR: ajuste.ACRESCIMO };
        const dados = await executar(op, { NFC_CODIGO: cupom.NFC_CODIGO, ...campos });
        if (!dados) return;
        setCupom(dados);
        preencherFormas(formas, numero(dados.NFC_VALORTOTAL));
    }

    const pago = formas.reduce((s, f) => s + numero(valores['P_' + f.CPG_CODIGO]), 0);
    const troco = Math.max(0, centavos(pago) - centavos(total)) / 100;
    const falta = Math.max(0, centavos(total) - centavos(pago)) / 100;
    const faltaPagar = centavos(pago) < centavos(total);

    async function finalizar() {
        if (faltaPagar) { PettMensagem.aviso('Ooops!', 'O valor pago é menor que o total da venda.'); return; }
        const pagamentos = formas
            .map(f => ({ CPG_CODIGO: f.CPG_CODIGO, VALOR: numero(valores['P_' + f.CPG_CODIGO]) }))
            .filter(p => p.VALOR > 0);
        setModal('');
        const dados = await executar('finalizar', { NFC_CODIGO: cupom.NFC_CODIGO, PAGAMENTOS: JSON.stringify(pagamentos) }, 'Emitindo a NFC-e...');
        if (!dados) { setModal('pagamento'); return; }
        setResultado(dados);
        setModal('resultado');
        setCupom(null);
        if (status.PARAMETROS?.PAR_NFCEIMPRIMIR === 'S' && dados.SITUACAO !== 'PENDENTE') imprimir(dados.NFC_CODIGO);
        // a contingencia pode ter sido ligada: atualiza a faixa e os pendentes.
        const novo = await executar('status');
        if (novo) setStatus(novo);
    }

    // DANFCE em PDF num iframe escondido; o navegador imprime (sem a janela com --kiosk-printing).
    async function reimprimir(d) {
        setModal('');
        if (d.LOC) await imprimir(d.NFC_CODIGO);
        focar();
    }

    // Rocker no ar: texto do DANFCE direto na termica; senao (ou se der erro), o PDF pelo navegador.
    async function imprimir(codigo) {
        if (rocker || await verificarRocker()) {
            const texto = await executar('danfce', { NFC_CODIGO: codigo, FORMATO: 'POS' });
            if (texto === null) return;
            try {
                await imprimirTextoRocker(texto);
                return;
            } catch (error) {
                PettMensagem.aviso('Impressora local', 'O Rocker não imprimiu (' + (error?.message || 'sem resposta') + '). O DANFCE vai pelo navegador.');
                verificarRocker();
            }
        }
        const pdf = await executar('danfce', { NFC_CODIGO: codigo });
        if (!pdf) return;
        const url = URL.createObjectURL(new Blob([base64ParaBytes(pdf)], { type: 'application/pdf' }));
        const f = iframe.current;
        if (!f) return;
        f.onload = () => {
            try { f.contentWindow.focus(); f.contentWindow.print(); } catch { window.open(url, '_blank'); }
        };
        f.src = url;
    }

    function fecharResultado() {
        setModal('');
        setResultado(null);
        focar();
    }

    // ###### SEFAZ ######

    async function alternarContingencia() {
        const ligar = online;
        if (!await PettMensagem.confirmar('Contingência off-line', ligar
            ? 'Ligar a contingência off-line? As vendas passam a ser emitidas sem a SEFAZ e precisam ser transmitidas depois.'
            : 'Desligar a contingência off-line? As vendas voltam a ser enviadas para a SEFAZ na hora.')) return;
        const dados = await executar('contingencia', { LIGAR: ligar ? 'S' : 'N' });
        if (dados) carregarStatus();
    }

    async function statusServico() {
        const dados = await executar('statusservico', {}, 'Consultando a SEFAZ...');
        if (dados) setTexto({ titulo: 'Status do serviço: ' + dados.CSTAT + ' - ' + dados.XMOTIVO, texto: dados.LOG });
    }

    // ###### TECLADO ######

    const acoes = useRef({});
    acoes.current = {
        F1: () => { setCpf({ CPF: '' }); setModal('cliente-cpf'); },
        F2: () => setModal('cliente'),
        F3: () => setModal('produto'),
        F4: () => setModal('vendedor'),
        F5: abrirDavs,
        F6: () => { if (cupom) { setItemCancelar({ SEQUENCIA: '' }); setModal('item'); } },
        F7: cancelarCupom,
        F10: abrirPagamento,
    };

    useEffect(() => {
        const tecla = (e) => {
            const acao = acoes.current[e.key];
            if (!acao) return;
            e.preventDefault(); // o F5 recarregaria a pagina.
            if (modal === '' && !menuItem && !ocupado) acao();
        };
        window.addEventListener('keydown', tecla);
        return () => window.removeEventListener('keydown', tecla);
    }, [modal, menuItem, ocupado]);

    return <div className="caixa">
        <div className="caixa-topo">
            <div className="caixa-titulo">Caixa NFC-e</div>
            <PettIf condicional={!!cupom}><PettBadge variant="blue" contador={false}>CUPOM {cupom?.NFC_CODIGO}</PettBadge></PettIf>
            <PettBadge variant={online ? 'green' : 'red'} contador={false}>{online ? 'ONLINE' : 'CONTINGÊNCIA OFF-LINE'}</PettBadge>
            <PettIf condicional={homologacao}><PettBadge variant="orange" contador={false}>HOMOLOGAÇÃO</PettBadge></PettIf>
            <PettBadge variant={rocker ? 'green' : 'neutral'} contador={false}>{rocker ? 'IMPRESSORA LOCAL' : 'IMPRESSÃO PELO NAVEGADOR'}</PettBadge>
            <PettIf condicional={numero(status.PENDENTES) > 0}>
                <PettBadge variant="orange" contador={false}>{status.PENDENTES} NFC-e pendente(s)</PettBadge>
            </PettIf>
            <div className="caixa-topo-botoes">
                <PettButton caption="Reimprimir" icone="print" click={() => setModal('reimprimir')}/>
                <PettButton caption="Status SEFAZ" icone="nfe" click={statusServico}/>
                <PettButton caption={online ? 'Ligar contingência' : 'Desligar contingência'} icone="gear" click={alternarContingencia}/>
                <PettButton caption="Contingências" icone="flash_red" click={() => navigate('/nfcescontingencias')}/>
                <PettButton caption="Notas" icone="search" click={() => navigate('/nfces')}/>
                <PettButton caption="Sair" icone="cancel" click={() => navigate('/')}/>
            </div>
        </div>

        <PettIf condicional={!online}>
            <PettAlert variant="red" titulo="Contingência off-line ligada" className="mb-2">
                As vendas estão sendo emitidas sem a SEFAZ. Desligue a contingência quando a SEFAZ voltar e transmita as notas pendentes.
            </PettAlert>
        </PettIf>

        <div className="caixa-corpo">
            <div className="caixa-itens">
                <PettIf condicional={itens.length > 0}>
                    <div className="caixa-lista-cabecalho">
                        <span>Itens do cupom</span>
                        <span>{itens.length} {itens.length === 1 ? 'item' : 'itens'} · {formatarQuantidade(quantidadeTotal)} {quantidadeTotal === 1 ? 'unidade' : 'unidades'}</span>
                    </div>
                </PettIf>
                <ul className="caixa-lista">
                    {itens.map((r) => (
                        <li key={r.NCI_SEQUENCIA} className={'caixa-item' + (r === ultimo ? ' caixa-item-ultimo' : '') +
                                (menuItem?.NCI_SEQUENCIA === r.NCI_SEQUENCIA ? ' caixa-item-menu' : '')}
                            title="Clique para cancelar o item; botão direito para as opções"
                            onClick={() => cancelarItem(r.NCI_SEQUENCIA)}
                            onContextMenu={(e) => { e.preventDefault(); setMenuItem(r); }}>
                            <span className="caixa-item-seq">{r.NCI_SEQUENCIA}</span>
                            <div className="caixa-item-info">
                                <div className="caixa-item-descricao">{r.NCI_DESCRICAO}</div>
                                <div className="caixa-item-detalhes">
                                    <span>Cód. {r.NCI_PRODUTO}</span>
                                    <span>CFOP {r.NCI_CFOP}</span>
                                    <span>CST {r.NCI_CSTICMS}</span>
                                </div>
                            </div>
                            <div className="caixa-item-valores">
                                <div className="caixa-item-total">{formatarMoedaStr(numero(r.NCI_VALORTOTAL))}</div>
                                <div className="caixa-item-unitario">
                                    {formatarQuantidade(r.NCI_QUANTIDADE)} {r.NCI_UNIDADE} × {formatarMoedaStr(numero(r.NCI_VALORUNIT))}
                                </div>
                            </div>
                            {colunaMenu(r)}
                        </li>
                    ))}
                </ul>
                <div ref={fimLista}/>
                <PettIf condicional={itens.length === 0}>
                    <div className="caixa-livre">CAIXA LIVRE</div>
                    <PettIf condicional={!!logoEmpresa && !cupom}>
                        <div className="caixa-logo">
                            <img src={logoEmpresa} alt={empresaSelecionada?.label || 'Logo da empresa'}/>
                        </div>
                    </PettIf>
                </PettIf>
            </div>

            <div className="caixa-painel">
                <div className="caixa-codigo" onKeyDown={(e) => { if (e.key === 'Enter') { e.preventDefault(); incluirItem(); } }}>
                    <PettFieldText key={chaveCampo} autoFocus size="col-12" label="CÓDIGO OU CÓDIGO DE BARRAS (QTDE*CÓDIGO)" name="CODIGO"
                        value={entrada.CODIGO} set={setEntrada} disabled={ocupado}/>
                </div>

                <div className="caixa-ultimo">
                    <div className="caixa-rotulo">Último item</div>
                    <div className="caixa-ultimo-nome">{ultimo ? ultimo.NCI_DESCRICAO : '-'}</div>
                    <div>{ultimo ? numero(ultimo.NCI_QUANTIDADE).toLocaleString('pt-BR') + ' x ' + formatarMoedaStr(ultimo.NCI_VALORUNIT) : ''}</div>
                </div>

                <div className="caixa-total">
                    <div className="caixa-total-cabecalho">
                        <span className="caixa-rotulo">Total</span>
                        <span className="caixa-rotulo">{itens.length} {itens.length === 1 ? 'item' : 'itens'}</span>
                    </div>
                    <div className="caixa-total-valor">{formatarMoedaStr(total)}</div>
                    <PettIf condicional={numero(cupom?.NFC_DESCVALOR) > 0 || numero(cupom?.NFC_ACREVALOR) > 0}>
                        <div className="caixa-total-ajustes">
                            <PettIf condicional={numero(cupom?.NFC_DESCVALOR) > 0}><span>Desconto: {formatarMoedaStr(cupom?.NFC_DESCVALOR)}</span></PettIf>
                            <PettIf condicional={numero(cupom?.NFC_ACREVALOR) > 0}><span>Acréscimo: {formatarMoedaStr(cupom?.NFC_ACREVALOR)}</span></PettIf>
                        </div>
                    </PettIf>
                </div>

                <div className="caixa-dados">
                    <span className="caixa-rotulo">Cupom</span>
                    <span>{cupom?.NFC_CODIGO ?? '-'} {numero(cupom?.NFC_VENDA) > 0 ? '(DAV ' + cupom.NFC_VENDA + ')' : ''}</span>
                    <span className="caixa-rotulo">Cliente</span>
                    <span>{cupom ? cupom.NFC_CLIENTE + ' - ' + (cupom.NFC_NOME ?? '') : '-'} {cupom?.NFC_CPF || cupom?.NFC_CNPJ || ''}</span>
                    <span className="caixa-rotulo">Vendedor</span>
                    <span>{cupom ? (cupom.NFC_VENDEDOR ?? '') + ' - ' + (cupom.VEN_NOME ?? '') : (status.VEN_NOME || '-')}</span>
                </div>

                <div className="caixa-teclas">
                    <PettButton className="caixa-tecla" click={() => { setCpf({ CPF: '' }); setModal('cliente-cpf'); }}>
                        <kbd>F1</kbd> CPF na nota
                    </PettButton>
                    <PettButton className="caixa-tecla" click={() => setModal('cliente')}>
                        <kbd>F2</kbd> Cliente
                    </PettButton>
                    <PettButton className="caixa-tecla" click={() => setModal('produto')}>
                        <kbd>F3</kbd> Produto
                    </PettButton>
                    <PettButton className="caixa-tecla" click={() => setModal('vendedor')} disabled={!cupom}>
                        <kbd>F4</kbd> Vendedor
                    </PettButton>
                    <PettButton className="caixa-tecla" click={abrirDavs} disabled={!!cupom}>
                        <kbd>F5</kbd> DAV
                    </PettButton>
                    <PettButton className="caixa-tecla" click={() => { setItemCancelar({ SEQUENCIA: '' }); setModal('item'); }} disabled={!cupom}>
                        <kbd>F6</kbd> Cancelar item
                    </PettButton>
                    <PettButton className="caixa-tecla caixa-tecla-larga" variant="red" click={cancelarCupom}>
                        <kbd>F7</kbd> {cupom ? 'Cancelar cupom' : 'Cancelar NFC-e autorizada'}
                    </PettButton>
                    <PettButton className="caixa-tecla caixa-tecla-pagamento" variant="green" size="lg" click={abrirPagamento} disabled={!cupom}>
                        <kbd>F10</kbd> Pagamento
                    </PettButton>
                </div>

                <div className={'caixa-certificado' + (!status.CERTIFICADOVALIDADE || numero(status.CERTIFICADODIAS) < 0 ? ' caixa-certificado-vencido' : numero(status.CERTIFICADODIAS) <= 30 ? ' caixa-certificado-vencendo' : '')}>
                    {!status.CERTIFICADOVALIDADE ? 'Sem certificado digital cadastrado'
                        : numero(status.CERTIFICADODIAS) < 0 ? 'Certificado digital vencido em ' + formatarDataStr(status.CERTIFICADOVALIDADE)
                        : 'Certificado digital válido até ' + formatarDataStr(status.CERTIFICADOVALIDADE) + ' (' + (numero(status.CERTIFICADODIAS) === 0 ? 'vence hoje' : numero(status.CERTIFICADODIAS) + (numero(status.CERTIFICADODIAS) === 1 ? ' dia' : ' dias')) + ')'}
                </div>
            </div>
        </div>

        <iframe ref={iframe} title="danfce" className="caixa-impressao"/>

        <ProdutosLoc showModal={modal === 'produto'} onCloseModal={(d) => { setModal(''); if (d.LOC) incluirItem(String(d.PRO_CODIGO)); else focar(); }}/>
        <ClientesLoc showModal={modal === 'cliente'} onCloseModal={(d) => { if (d.LOC) identificarCliente({ CLI_CODIGO: d.CLI_CODIGO }); else { setModal(''); focar(); } }}/>
        <VendedoresLoc showModal={modal === 'vendedor'} onCloseModal={(d) => { if (d.LOC) identificarVendedor(d.VEN_CODIGO); else { setModal(''); focar(); } }}/>

        <PettModal show={modal === 'cliente-cpf'} title="CPF/CNPJ na nota" fechar={false} size="md">
            <PettFieldText size="col-12" label="CPF OU CNPJ DO CONSUMIDOR" name="CPF" value={cpf.CPF} set={setCpf} keyfilter="int" autoFocus/>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Confirmar" icone="checkmark" click={() => identificarCliente({ CLI_CODIGO: cupom?.NFC_CLIENTE ?? 1, CPF: cpf.CPF })}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => { setModal(''); focar(); }}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={modal === 'cancelar-nfce'} title="Cancelar NFC-e autorizada" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldText size="col-4" label="NÚMERO DA NFC-E" name="NFC_CODIGO" value={cancelamento.NFC_CODIGO} readOnly disabled/>
                <PettFieldText size="col-8" label="VALOR TOTAL" name="NFC_VALORTOTAL" value={formatarMoedaStr(cancelamento.NFC_VALORTOTAL)} readOnly disabled/>
                <PettFieldText size="col-12" label="CLIENTE" name="NFC_NOME" value={cancelamento.NFC_NOME} readOnly disabled/>
                <PettFieldText size="col-12" label="JUSTIFICATIVA (MÍNIMO 15 CARACTERES)" name="JUSTIFICATIVA" value={cancelamento.JUSTIFICATIVA} set={setCancelamento} maxLength={255} autoFocus/>
            </div>
            <div className="small mt-2">A SEFAZ aceita o cancelamento da NFC-e, em geral, até 30 minutos depois da autorização.</div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Cancelar NFC-e" icone="trash_can" variant="red" click={cancelarNfce}/>
                    <PettButton caption="Voltar" icone="cancel" click={() => { setModal(''); focar(); }}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={modal === 'alterar-item'} title={'Item ' + (alterarItem.SEQUENCIA ?? '') + ' - ' + (alterarItem.NCI_DESCRICAO ?? '')} fechar={false} size="md">
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-4" label="CFOP" name="NCI_CFOP" value={alterarItem.NCI_CFOP ?? ''} set={setAlterarItem} onClick={() => setLocalizador('naturezas')} onBlur={(e) => localizar(NATUREZAS, e.target.value, setAlterarItem, mapaNaturezas)}/>
                <PettFieldText size="col-8" label="NATUREZA" name="NAT_DESCRICAO" value={alterarItem.NAT_DESCRICAO ?? ''} readOnly disabled/>
            </div>
            <div className="row g-1">
                <PettFieldLoc size="col-4" label="CST ICMS" name="NCI_CSTICMS" value={alterarItem.NCI_CSTICMS ?? ''} set={setAlterarItem} onClick={() => setLocalizador('icms')} onBlur={(e) => localizar(ICMS, e.target.value, setAlterarItem, mapaIcms)}/>
                <PettFieldText size="col-8" label="DESCRIÇÃO CST" name="ICM_DESCRICAO" value={alterarItem.ICM_DESCRICAO ?? ''} readOnly disabled/>
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gravar" icone="checkmark" click={gravarItem}/>
                    <PettButton caption="Voltar" icone="cancel" click={() => { setModal(''); focar(); }}/>
                </div>
            </PettModal.Footer>
        </PettModal>
        <IcmsLoc showModal={localizador === 'icms'} onCloseModal={(d) => { selecionar(d, setAlterarItem, mapaIcms); setLocalizador(''); }}/>
        <NaturezasLoc showModal={localizador === 'naturezas'} onCloseModal={(d) => { selecionar(d, setAlterarItem, mapaNaturezas); setLocalizador(''); }}/>

        <NfcesLoc showModal={modal === 'reimprimir'} titulo="Reimprimir cupom: escolha a NFC-e" onCloseModal={reimprimir}/>
        <NfcesLoc showModal={modal === 'localizar-cancelar'} titulo="Cancelar NFC-e autorizada: escolha o cupom" onCloseModal={escolherCancelar}/>

        <PettModal show={modal === 'item'} title="Cancelar item" fechar={false} size="sm">
            <PettFieldText size="col-12" label="NÚMERO DO ITEM" name="SEQUENCIA" value={itemCancelar.SEQUENCIA} set={setItemCancelar} keyfilter="int" autoFocus/>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Cancelar item" icone="trash_can" variant="red" click={() => cancelarItem(itemCancelar.SEQUENCIA)}/>
                    <PettButton caption="Voltar" icone="cancel" click={() => { setModal(''); focar(); }}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={modal === 'dav'} title="DAVs em aberto" fechar={false} size="lg">
            <PettGrid listagem={davs} rowSelect={carregarDav}>
                <PettColumn field="VED_CODIGO" header="Pedido"></PettColumn>
                <PettColumn field="CLI_NOME" header="Cliente"></PettColumn>
                <PettColumn field="VEN_NOME" header="Vendedor"></PettColumn>
                <PettColumn field="VED_VALORTOTAL" header="Valor" body={(r) => formatarMoeda(r, 'VED_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
            </PettGrid>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Voltar" icone="cancel" click={() => { setModal(''); focar(); }}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={modal === 'pagamento'} title={'Pagamento do cupom ' + (cupom?.NFC_CODIGO ?? '')} fechar={false} size="lg">
            <div className="caixa-pagamento-total">Total: {formatarMoedaStr(total)}</div>
            <div className="row g-1 mb-2">
                {formas.map(f =>
                    <PettFieldMoney key={f.CPG_CODIGO} size="col-md-4 col-sm-6" label={f.CPG_DESCRICAO} name={'P_' + f.CPG_CODIGO}
                        value={valores['P_' + f.CPG_CODIGO] ?? 0} set={setValores}/>
                )}
            </div>
            <div className="d-flex flex-wrap gap-3 mb-3">
                <span>Pago: <strong>{formatarMoedaStr(pago)}</strong></span>
                <span>Falta: <strong>{formatarMoedaStr(falta)}</strong></span>
                <span>Troco: <strong className="caixa-troco">{formatarMoedaStr(troco)}</strong></span>
            </div>
            <strong>Desconto e acréscimo</strong> <span className="small">(um anula o outro, como no Firenet)</span>
            <div className="row g-1 align-items-end pt-1">
                <PettFieldMoney size="col-md-3 col-sm-6" label="DESCONTO (R$)" name="DESCONTO" value={ajuste.DESCONTO} set={setAjuste}/>
                <PettFieldText size="col-md-2 col-sm-6" label="OU DESCONTO (%)" name="PERCENTUAL" value={ajuste.PERCENTUAL} set={setAjuste} keyfilter="num"/>
                <div className="col-md-2 col-sm-12"><PettButton caption="Aplicar" click={() => aplicarAjuste('desconto')}/></div>
                <PettFieldMoney size="col-md-3 col-sm-6" label="ACRÉSCIMO (R$)" name="ACRESCIMO" value={ajuste.ACRESCIMO} set={setAjuste}/>
                <div className="col-md-2 col-sm-6"><PettButton caption="Aplicar" click={() => aplicarAjuste('acrescimo')}/></div>
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Finalizar venda" icone="checkmark" variant="green" size="lg" click={finalizar} disabled={ocupado || faltaPagar} icoSize={25}/>
                    <PettButton caption="Continuar a venda" icone="cancel"  size="lg" click={() => { setModal(''); focar(); }} icoSize={25}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={modal === 'resultado'} title={resultado?.SITUACAO === 'AUTORIZADA' ? 'Venda concluída' : 'Atenção'} fechar={false} size="md">
            <PettAlert variant={corSituacao[resultado?.SITUACAO] ?? 'blue'} titulo={'Cupom ' + (resultado?.NFC_CODIGO ?? '')}>
                {resultado?.MENSAGEM}
            </PettAlert>
            <PettIf condicional={numero(resultado?.NFCE?.NFC_VALORTROCO) > 0}>
                <div className="caixa-pagamento-total mt-3">Troco: {formatarMoedaStr(resultado?.NFCE?.NFC_VALORTROCO)}</div>
            </PettIf>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Imprimir DANFCE" icone="print" click={() => imprimir(resultado?.NFC_CODIGO)} disabled={resultado?.SITUACAO === 'PENDENTE'}/>
                    <PettButton caption="Log" icone="menu" click={() => setTexto({ titulo: 'Log da venda', texto: resultado?.LOG })}/>
                    <PettButton caption="Nova venda" icone="checkmark" variant="green" click={fecharResultado}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={!!texto} title={texto?.titulo ?? ''} fechar={false} size="lg">
            <div className="font-monospace small" style={{ whiteSpace: 'pre-wrap', maxHeight: '60vh', overflow: 'auto' }}>{texto?.texto}</div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={() => setTexto(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </div>
}

export default CaixaNfce;

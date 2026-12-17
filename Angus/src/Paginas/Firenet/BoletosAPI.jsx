//Atualizacoes:
//2026.12.01 - Criada a partir do FormBoletosAPIRegistro do Firenet (rota firenet/boletosapi do Phill): registrar, consultar pagamentos
//             (baixa automatica), detalhar, cancelar no banco e PDF do boleto pela API do banco. Por enquanto so o Banco Inter.
//2026.12.01 - Coluna de selecao do grid com largura fixa (45px).
//2026.12.01 - Sicoob (756): Consultar Pagamentos pelos boletos marcados (CONTA.LIQUIDACAO = 'MARCADOS').
//2026.12.01 - Sicredi (748) no aviso dos bancos disponiveis (tambem liquida pelos boletos marcados).
//2026.12.01 - Banco do Brasil (001); o PDF do Banco some quando a conta nao tem PDF pela API (CONTA.PDF = 'N').
//2026.12.01 - Ailos (085): botao Autorizar Ailos (login do cooperado no site da Ailos) e situacao da autorizacao; Cancelar no
//             Banco some quando a conta nao tem baixa pela API (CONTA.CANCELAR = 'N').
//2026.12.01 - Santander, Itau, Bradesco e C6 no aviso dos bancos disponiveis.
//2026.12.02 - VENDEDOR (CAIXA) comeca com o vendedor do usuario logado (useVendedorUsuario).
//2026.12.09 - Avisos no PettAlert do pacote (antes div com as classes alert do Bootstrap).
//2026.12.09 - Parametros ?conta=&nome=&codigos= (Gerar Boletos da NF-e): abre na conta, com os boletos cadastrados hoje e os gerados ja
//             marcados, como o Firenet abria o FormBoletosAPIRegistro depois de gerar.
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
import { useContext, useEffect, useRef, useState } from 'react';
import { useSearchParams } from 'react-router-dom';

import { PettAlert } from 'pett-componentes';
import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';
import { PettTab } from 'pett-componentes';
import { PettTabPanel } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, CLIENTES, CONTAS, VENDEDORES } from '../../Hooks/useLocalizar';
import { useVendedorUsuario } from '../../Hooks/useVendedorUsuario';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ColunaCentral from '../../Componentes/ColunaCentral';
import ContasLoc from '../../Componentes/Localizadores/ContasLoc';
import Rodape from '../../Componentes/Rodape';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { formatarDataFb, formatarDataStr2, formatarMoeda, pdfViewer, primeiroDiaMes, tratarCatch, ultimoDiaMes } from '../../Funcoes';

const ENDPOINT = 'firenet/boletosapi';

const mapaContas     = { CON_CODIGO: 'CON_CODIGO', CON_NOME: 'CON_NOME' };
const mapaClientes   = { BOL_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaVendedores = { VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

const selectTipoData = [
    { value: 'CADASTRO', label: 'CADASTRO' },
    { value: 'VENCIMENTO', label: 'VENCIMENTO' },
    { value: 'PAGAMENTO', label: 'PAGAMENTO' },
];

const selectStatus = [
    { value: 'TODOS', label: 'TODOS' },
    { value: 'ABERTOS', label: 'ABERTOS' },
    { value: 'BAIXADOS', label: 'BAIXADOS' },
    { value: 'CANCELADOS', label: 'CANCELADOS' },
];

const selectNaoRegistrados = [
    { value: 'N', label: 'TODOS' },
    { value: 'S', label: 'SÓ OS NÃO REGISTRADOS' },
];

// cores do DBGrid3DrawColumnCell do Firenet: aberto, baixado e cancelado.
const statusBoleto = (status) => {
    if (status==='A') return <PettBadge variant="blue">ABERTO</PettBadge>;
    if (status==='B') return <PettBadge variant="green">BAIXADO</PettBadge>;
    if (status==='C') return <PettBadge variant="red">CANCELADO</PettBadge>;
    return status ?? '';
};

// S = tem o Pix do banco; P = enviado, aguardando o banco (Inter); N = nao registrado.
const registrado = (valor) => {
    if (valor==='S') return <PettBadge variant="green">SIM</PettBadge>;
    if (valor==='P') return <PettBadge variant="yellow">PENDENTE</PettBadge>;
    return <PettBadge variant="gray">NÃO</PettBadge>;
};

function BoletosAPI() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const [ params ] = useSearchParams();
    const contaParam = params.get('conta') ?? '';
    // boletos que ja abrem marcados (vindos do Gerar Boletos da NF-e); usados so na primeira pesquisa.
    const codigosIniciais = useRef((params.get('codigos') ?? '').split(',').map(Number).filter(Boolean));
    const [ filtros, setFiltros ] = useState({
        CON_CODIGO: contaParam,
        CON_NOME: contaParam ? (params.get('nome') ?? '') : '',
        TIPODATA: contaParam ? 'CADASTRO' : 'VENCIMENTO',
        DATAINICIAL: contaParam ? formatarDataFb(new Date()) : formatarDataFb(primeiroDiaMes()),
        DATAFINAL: contaParam ? formatarDataFb(new Date()) : formatarDataFb(ultimoDiaMes()),
        STATUS: 'ABERTOS',
        NAOREGISTRADOS: 'N',
        BOL_CLIENTE: '',
        CLI_NOME: '',
        VENDEDOR: '',
        VEN_NOME: '',
    });
    const [ conta, setConta ] = useState(null);
    const [ boletos, setBoletos ] = useState([]);
    const [ marcados, setMarcados ] = useState([]);
    const [ resultados, setResultados ] = useState([]);
    const [ log, setLog ] = useState('');
    const [ aba, setAba ] = useState(0);
    const [ carregando, setCarregando ] = useState(false);
    const [ processando, setProcessando ] = useState(false);
    const [ showContasLoc, setShowContasLoc ] = useState(false);
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    // vendedor do fluxo de caixa na baixa: o do usuario logado, se o filtro ainda estiver vazio.
    useVendedorUsuario((v) => setFiltros(prev => prev.VENDEDOR ? prev : { ...prev, VENDEDOR: v.VEN_CODIGO, VEN_NOME: v.VEN_NOME }));

    function novoFormData(op) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('CON_CODIGO', filtros.CON_CODIGO ?? '');
        return formData;
    }

    // conta padrao (PAR_CONTAPADRAO), como no FormCreate do Firenet. Com a conta na URL, ja pesquisa nela.
    useEffect(() => {
        if (contaParam) { pesquisar(); return; }
        async function carregarParametros() {
            try {
                const response = await Api.post(ENDPOINT, novoFormData('parametros'));
                if (response.data.erro === 'S') throw response;
                const padrao = response.data.msg;
                if (padrao?.CON_CODIGO) {
                    setFiltros(prev => ({ ...prev, CON_CODIGO: String(padrao.CON_CODIGO), CON_NOME: padrao.CON_NOME }));
                    setConta(padrao);
                }
            } catch (error) {
                tratarCatch('BoletosAPI parametros', error, logout);
            }
        }
        carregarParametros();
        //eslint-disable-next-line
    }, []);

    async function pesquisar() {
        if (!filtros.CON_CODIGO) { PettMensagem.aviso('Ooops!', 'Informe a conta.'); return; }
        const formData = novoFormData('listar');
        formData.set('TIPODATA', filtros.TIPODATA);
        formData.set('datainicial', formatarDataFb(filtros.DATAINICIAL));
        formData.set('datafinal', formatarDataFb(filtros.DATAFINAL));
        formData.set('STATUS', filtros.STATUS);
        formData.set('NAOREGISTRADOS', filtros.NAOREGISTRADOS);
        formData.set('BOL_CLIENTE', filtros.BOL_CLIENTE ?? '');
        setCarregando(true);
        try {
            const response = await Api.post(ENDPOINT, formData);
            if (response.data.erro === 'S') throw response;
            const lista = response.data.msg || [];
            setBoletos(lista);
            setConta(response.data.CONTA || null);
            setMarcados(lista.map(b => b.BOL_CODIGO).filter(c => codigosIniciais.current.includes(Number(c))));
            codigosIniciais.current = [];
        } catch (error) {
            tratarCatch('BoletosAPI listar', error, logout);
        } finally {
            setCarregando(false);
        }
    }

    function marcar(codigo, valor) {
        setMarcados(prev => valor ? [...prev.filter(c => c !== codigo), codigo] : prev.filter(c => c !== codigo));
    }

    const marcarTodos = () => setMarcados(boletos.map(b => b.BOL_CODIGO));
    const inverter = () => setMarcados(boletos.filter(b => !marcados.includes(b.BOL_CODIGO)).map(b => b.BOL_CODIGO));

    // Inter: consulta de pagamentos pelo periodo. Sicoob: pelos boletos marcados (consulta um a um).
    const liquidarMarcados = conta?.LIQUIDACAO === 'MARCADOS';

    // registrar, detalhar e cancelar: os boletos marcados. liquidar: as cobrancas do periodo no banco (ou os marcados, no Sicoob).
    async function executar(op, titulo, pergunta) {
        if (!filtros.CON_CODIGO) { PettMensagem.aviso('Ooops!', 'Informe a conta.'); return; }
        if ((op !== 'liquidar' || liquidarMarcados) && marcados.length === 0) { PettMensagem.aviso('Ooops!', 'Nenhum boleto selecionado.'); return; }
        const confirmou = await PettMensagem.confirmar(titulo, pergunta);
        if (!confirmou) return;

        const formData = novoFormData(op);
        formData.set('CODIGOS', marcados.join(','));
        formData.set('TIPODATA', filtros.TIPODATA);
        formData.set('datainicial', formatarDataFb(filtros.DATAINICIAL));
        formData.set('datafinal', formatarDataFb(filtros.DATAFINAL));
        formData.set('VENDEDOR', filtros.VENDEDOR ?? '');
        setProcessando(true);
        PettMensagem.carregando('Processando...', 'Comunicando com o banco...');
        try {
            const response = await Api.post(ENDPOINT, formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            setResultados(response.data.msg || []);
            setLog(response.data.LOG || '');
            setAba(0);
            PettMensagem.sucesso('Processo concluído', 'Veja o resultado de cada boleto na aba Resultados.');
            pesquisar();
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('BoletosAPI '+op, error, logout);
        } finally {
            setProcessando(false);
        }
    }

    const registrar = () => executar('registrar', 'Registrar boletos?', 'Você tem '+marcados.length+' boleto(s) selecionado(s). Realizar o registro deles no banco?');
    const detalhar  = () => executar('detalhar', 'Detalhar boletos?', 'Você tem '+marcados.length+' boleto(s) selecionado(s). Deseja detalhar cada um deles?');
    const cancelar  = () => executar('cancelar', 'Cancelar no banco?', 'Você tem '+marcados.length+' boleto(s) selecionado(s). Realizar o cancelamento deles no banco? O boleto do sistema continua como está.');
    const liquidar  = () => executar('liquidar', 'Consultar pagamentos?', liquidarMarcados
        ? 'Você tem '+marcados.length+' boleto(s) selecionado(s). Consultar cada um deles no banco e baixar no sistema os que foram pagos?'
        : 'Consultar no banco os boletos com '+filtros.TIPODATA.toLowerCase()+' no período informado e baixar no sistema os que foram pagos?');

    // PDF gerado pelo banco: um boleto por vez.
    async function abrirPDF() {
        if (marcados.length !== 1) { PettMensagem.aviso('Ooops!', 'Selecione um boleto (só um) para ver o PDF do banco.'); return; }
        const formData = novoFormData('pdf');
        formData.set('BOL_CODIGO', marcados[0]);
        PettMensagem.carregando('Processando...', 'Buscando o PDF no banco...');
        try {
            const response = await Api.post(ENDPOINT, formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            pdfViewer(response.data.msg);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('BoletosAPI pdf', error, logout);
        }
    }

    // Ailos: o login do cooperado e feito no site da Ailos, que devolve a autorizacao ao Phill (callback). A janela e aberta
    // antes da chamada para o navegador nao bloquear o pop-up.
    async function autorizarAilos() {
        if (!filtros.CON_CODIGO) { PettMensagem.aviso('Ooops!', 'Informe a conta.'); return; }
        const janela = window.open('', '_blank');
        try {
            const response = await Api.post(ENDPOINT, novoFormData('autorizar'));
            if (response.data.erro === 'S') throw response;
            setLog(response.data.LOG || '');
            if (janela) janela.location.href = response.data.msg;
            else window.open(response.data.msg, '_blank');
            PettMensagem.info('Autorização da Ailos', 'Faça o login com a cooperativa, a conta e a senha na janela que abriu. Depois, clique em Pesquisar para atualizar a situação.');
        } catch (error) {
            if (janela) janela.close();
            tratarCatch('BoletosAPI autorizar', error, logout);
        }
    }

    // o clique no switch nao chega na linha.
    const bodyMarcar = (rowData) => (
        <div className="d-flex justify-content-center" onClick={(e) => e.stopPropagation()}>
            <PettSwitch checked={marcados.includes(rowData.BOL_CODIGO)} onChange={(e) => marcar(rowData.BOL_CODIGO, e.value === true)}/>
        </div>
    );

    const semAPI = conta && conta.API !== 'S';

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Boletos - API do Banco" linkBack="/boletos">
            <PettButton caption="Registrar"            icone="paper_plane" click={registrar} disabled={processando}/>
            <PettButton caption="Consultar Pagamentos" icone="flash_green" click={liquidar}  disabled={processando}/>
            <PettButton caption="Detalhar"             icone="search"      click={detalhar}  disabled={processando}/>
            <PettButton caption="Cancelar no Banco"    icone="cancel"      click={cancelar}  disabled={processando} condicional={conta?.CANCELAR !== 'N'}/>
            <PettButton caption="Autorizar Ailos"      icone="key_security" click={autorizarAilos} disabled={processando} condicional={conta?.AUTORIZACAO === 'S'}/>
            <PettButton caption="PDF do Banco"         icone="print"       click={abrirPDF}  disabled={processando} condicional={conta?.PDF !== 'N'}/>
        </BarraOpcoes>

        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-xl-1 col-lg-2 col-md-3 col-sm-6" label="DATA" name="TIPODATA" value={filtros.TIPODATA} set={setFiltros} options={selectTipoData}/>
                <PettFieldDate size="col-xl-1 col-lg-2 col-md-3 col-sm-6" label="DE" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-xl-1 col-lg-2 col-md-3 col-sm-6" label="ATÉ" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
                <PettFieldDrop size="col-xl-1 col-lg-2 col-md-3 col-sm-6" label="STATUS" name="STATUS" value={filtros.STATUS} set={setFiltros} options={selectStatus}/>
                <PettFieldDrop size="col-xl-2 col-lg-3 col-md-4 col-sm-6" label="REGISTRO NO BANCO" name="NAOREGISTRADOS" value={filtros.NAOREGISTRADOS} set={setFiltros} options={selectNaoRegistrados}/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CONTA" name="CON_CODIGO" value={filtros.CON_CODIGO} set={setFiltros} keyfilter="int" onClick={() => setShowContasLoc(true)} onBlur={(e) => localizar(CONTAS, e.target.value, setFiltros, mapaContas)}/>
                <PettFieldText size="col-lg-4 col-md-5 col-sm-8" label="NOME CONTA" name="CON_NOME" value={filtros.CON_NOME} readOnly disabled/>
                <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="BANCO" name="BAN_NOME" value={conta ? (String(conta.CON_BANCO ?? '').padStart(3,'0')+' - '+(conta.BAN_NOME ?? '')) : ''} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CLIENTE" name="BOL_CLIENTE" value={filtros.BOL_CLIENTE} set={setFiltros} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setFiltros, mapaClientes)}/>
                <PettFieldText size="col-lg-4 col-md-5 col-sm-8" label="NOME CLIENTE" name="CLI_NOME" value={filtros.CLI_NOME} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="VENDEDOR (CAIXA)" name="VENDEDOR" value={filtros.VENDEDOR} set={setFiltros} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaVendedores)}/>
                <PettFieldText size="col-lg-4 col-md-5 col-sm-8" label="NOME VENDEDOR" name="VEN_NOME" value={filtros.VEN_NOME} readOnly disabled/>
            </div>

            <PettIf condicional={semAPI}>
                <PettAlert variant="orange" className="mt-2 mb-2">
                    A API deste banco ainda não está disponível no Angus. Por enquanto: Banco do Brasil (001), Santander (033), Banco Inter (077), Ailos (085), Bradesco (237), C6 Bank (336), Itaú (341), Sicredi (748) e Sicoob (756).
                </PettAlert>
            </PettIf>
            <PettIf condicional={conta?.AUTORIZACAO === 'S' && !!conta?.AUTORIZADOATE}>
                <PettAlert variant="green" className="mt-2 mb-2">
                    Conta autorizada na Ailos até {conta?.AUTORIZADOATE}. O Phill renova a autorização sozinho enquanto estiver no ar.
                </PettAlert>
            </PettIf>
            <PettIf condicional={conta?.AUTORIZACAO === 'S' && !conta?.AUTORIZADOATE}>
                <PettAlert variant="orange" className="mt-2 mb-2">
                    Esta conta ainda não está autorizada na Ailos (ou a autorização venceu). Use o botão Autorizar Ailos antes de registrar ou consultar.
                    A Ailos não permite baixar, cancelar nem gerar o PDF do boleto pela API.
                </PettAlert>
            </PettIf>
            <div className="small mb-2">
                {liquidarMarcados
                    ? 'Consultar Pagamentos consulta no banco cada boleto marcado e baixa no sistema os que foram pagos.'
                    : 'Consultar Pagamentos usa a conta e o período (não os boletos marcados) e baixa no sistema os boletos pagos.'}{' '}
                O vendedor é o do lançamento no fluxo de caixa; sem ele, vale o vendedor da primeira conta a receber de cada boleto.
            </div>

            <div className="d-flex gap-1 mb-1 mt-3">
                <PettButton caption="Pesquisar" icone="search" click={pesquisar} disabled={carregando || processando}/>
                <PettButton caption="Marcar Todos" icone="checkmark" click={marcarTodos} disabled={boletos.length===0}/>
                <PettButton caption="Inverter" icone="reset" click={inverter} disabled={boletos.length===0}/>
                <span className="align-self-center ms-2">{marcados.length} de {boletos.length} selecionado(s)</span>
            </div>

            <PettGrid listagem={boletos} scrollHeight="40vh" emptyMessage={carregando ? 'Pesquisando...' : 'Nenhum boleto encontrado.'}>
                <PettColumn header="" body={bodyMarcar} align="center" width={45} resizable={false}></PettColumn>
                <PettColumn field="BOL_CODIGO" header="Boleto" sortable></PettColumn>
                <PettColumn field="BOL_NOME" header="Cliente" sortable></PettColumn>
                <PettColumn field="BOL_DTVENCIMENTO" header="Vencimento" body={(rowData) => formatarDataStr2(rowData,'BOL_DTVENCIMENTO')} sortable align="center" alignHeader="center"></PettColumn>
                <PettColumn field="BOL_VALORTOTAL" header="Valor" body={(rowData) => formatarMoeda(rowData,'BOL_VALORTOTAL')} sortable align="right" alignHeader="right"></PettColumn>
                <PettColumn field="BOL_STATUS" header="Status" body={(rowData) => statusBoleto(rowData.BOL_STATUS)} sortable align="center" alignHeader="center"></PettColumn>
                <PettColumn field="REGISTRADO" header="Registrado" body={(rowData) => registrado(rowData.REGISTRADO)} sortable align="center" alignHeader="center"></PettColumn>
                <PettColumn field="BOL_NOSSONUMERO" header="Nosso Número" sortable></PettColumn>
            </PettGrid>

            <PettTab className="mt-3 mb-5" activeIndex={aba} onTabChange={setAba}>
                <PettTabPanel header={'Resultados ('+resultados.length+')'}>
                    <PettGrid listagem={resultados} scrollHeight="40vh" emptyMessage="Nenhum processo executado.">
                        <PettColumn field="BOL_CODIGO" header="Boleto" sortable></PettColumn>
                        <PettColumn field="BOL_NOME" header="Cliente" sortable></PettColumn>
                        <PettColumn field="BOL_STATUS" header="Status" body={(rowData) => statusBoleto(rowData.BOL_STATUS)} sortable align="center" alignHeader="center"></PettColumn>
                        <PettColumn field="SITUACAO" header="Situação no Banco" sortable></PettColumn>
                        <PettColumn field="VALORPAGO" header="Valor Pago" body={(rowData) => formatarMoeda(rowData,'VALORPAGO')} sortable align="right" alignHeader="right"></PettColumn>
                        <PettColumn field="MENSAGEM" header="Mensagem" sortable></PettColumn>
                    </PettGrid>
                </PettTabPanel>
                <PettTabPanel header="Retorno do Banco">
                    <pre className="small p-2 border rounded" style={{ maxHeight: '40vh', overflow: 'auto', whiteSpace: 'pre-wrap', wordBreak: 'break-all' }}>{log || 'Nenhuma chamada ao banco.'}</pre>
                </PettTabPanel>
            </PettTab>
        </ColunaCentral>
        <Rodape />

        <ContasLoc showModal={showContasLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaContas); setShowContasLoc(false); }}/>
        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaClientes); setShowClientesLoc(false); }}/>
        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaVendedores); setShowVendedoresLoc(false); }}/>
    </>
}

export default BoletosAPI;

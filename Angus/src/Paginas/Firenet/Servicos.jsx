//Atualizacoes:
//2026.12.18 - Criada a partir do FormServicos do Firenet (rota firenet/servicos do Phill): capa da OS com equipamento e tecnico,
//             abas Geral, Itens, Horas, Checklist, Observacoes e Totais; Opcoes com finalizar, reabrir, baixar (gera o pedido de
//             venda), transferir para outro cliente, atualizar valores, checklist e excluir itens; Imprimir (modelos A5/A4),
//             Relatorios (ServicosRel) e Enviar por e-mail (EmailsEnviar com o PDF da OS).
//2026.12.18 - Aba Reforma Tributaria (totais de IBS/CBS/IS, como na venda), Valor Total RTC no topo e a descricao do status
//             no checklist, em badge (cinza, verde, laranja e vermelho).
import { useContext, useEffect, useState } from 'react';
import { useParams } from 'react-router-dom';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettTab } from 'pett-componentes';
import { PettTabPanel } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { useLocalizar, CLIENTES, EQUIPAMENTOS, VENDEDORES } from '../../Hooks/useLocalizar';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useRelatorio } from '../../Hooks/useRelatorio';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import EquipamentosLoc from '../../Componentes/Localizadores/EquipamentosLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import EmailsEnviar from './EmailsEnviar';
import ServicosCheck from './ServicosCheck';
import ServicosHoras from './ServicosHoras';
import ServicosItens from './ServicosItens';
import ServicosRel from './ServicosRel';
import { selectAndamentoServico, selectDataServico, selectStatusChecklist, selectStatusServico, selectTabelaPreco } from '../../Combox';
import { base64ParaBytes, formatarDataFb, formatarDataStr, formatarDataStr2, formatarMoeda, formatarMoedaStr, primeiroDiaMes, tratarCatch, ultimoDiaMes } from '../../Funcoes';

const statusPesquisa = [{ value: '', label: 'TODAS' }, ...selectStatusServico];

// status do item do checklist em badge, com a cor do selectStatusChecklist.
const badgeChecklist = (rowData) => {
    const opcao = selectStatusChecklist.find((o) => o.value===rowData.SCK_STATUS);
    return opcao ? <PettBadge variant={opcao.cor}>{opcao.label}</PettBadge> : rowData.SCK_STATUS;
};

// periodo padrao: o mes atual, pela data de entrada.
const pesquisaVazia = {
    SER_CODIGO: '', CLI_NOME: '', SER_STATUS: '', EQP_SERIE: '', EQP_MODELO: '', EQP_MARCA: '', SER_LOCALIZACAO: '',
    DATA: 'ENTRADA',
    DATAINICIAL: formatarDataFb(primeiroDiaMes()),
    DATAFINAL: formatarDataFb(ultimoDiaMes()),
};

const vazio = {
    SER_CODIGO: '', SER_STATUS: 'A', SER_ANDAMENTO: 'AGUARDANDO INICIO', SER_CLIENTE: '', CLI_NOME: '', CLI_FONE1: '', CLI_EMAIL: '',
    SER_EQUIPAMENTO: '', EQP_DESCRICAO: '', EQP_MARCA: '', EQP_MODELO: '', EQP_SERIE: '',
    SER_TECNICO: '', VEN_NOME: '', SER_TABELAPRECO: '',
    SER_DTENTRADA: '', SER_DTPREVISAO: '', SER_DTTECNICO: '', SER_DTSAIDA: '',
    SER_LOCALIZACAO: '', SER_KMATUAL: '', SER_ACESSORIOS: '', SER_DEFEITO: '', SER_CONSERTO: '', SER_OBSERVACOES: '',
    ITENS: [], HORAS: [], CHECK: [],
};

// Campos enviados ao salvar (o cliente so vale na inclusao: a troca e pelo Transferir).
const transformarDados = (dados) => ({
    SER_CODIGO: dados.SER_CODIGO ?? '',
    SER_CLIENTE: dados.SER_CLIENTE ?? '',
    SER_EQUIPAMENTO: dados.SER_EQUIPAMENTO ?? '',
    SER_TECNICO: dados.SER_TECNICO ?? '',
    SER_ANDAMENTO: dados.SER_ANDAMENTO ?? '',
    SER_TABELAPRECO: dados.SER_TABELAPRECO ?? '',
    SER_DTENTRADA: formatarDataFb(dados.SER_DTENTRADA),
    SER_DTPREVISAO: formatarDataFb(dados.SER_DTPREVISAO),
    SER_DTTECNICO: formatarDataFb(dados.SER_DTTECNICO),
    SER_DTSAIDA: formatarDataFb(dados.SER_DTSAIDA),
    SER_LOCALIZACAO: dados.SER_LOCALIZACAO ?? '',
    SER_KMATUAL: dados.SER_KMATUAL ?? '',
    SER_ACESSORIOS: dados.SER_ACESSORIOS ?? '',
    SER_DEFEITO: dados.SER_DEFEITO ?? '',
    SER_CONSERTO: dados.SER_CONSERTO ?? '',
    SER_OBSERVACOES: dados.SER_OBSERVACOES ?? '',
});

const mapaClientes     = { SER_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaEquipamentos = { SER_EQUIPAMENTO: 'EQP_CODIGO', EQP_DESCRICAO: 'EQP_DESCRICAO', EQP_MARCA: 'EQP_MARCA', EQP_MODELO: 'EQP_MODELO', EQP_SERIE: 'EQP_SERIE' };
const mapaTecnicos     = { SER_TECNICO: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

const corStatus = { A: 'blue', F: 'green', B: 'yellow' };
const textoStatus = { A: 'ABERTA', F: 'FINALIZADA', B: 'BAIXADA' };

// hora do Phill (hh:mm:ss ou data e hora) so com hh:mm.
const hhmm = (valor) => {
    const achou = String(valor ?? '').match(/(\d{2}):(\d{2})/);
    return achou ? achou[1] + ':' + achou[2] : '';
};

function Servicos() {
    const { id } = useParams();
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/servicos', 'Servicos listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Servicos', pesquisaVazia);
    const { imprimir } = useRelatorio('firenet/servicos', 'Servicos imprimir');

    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showEquipamentosLoc, setShowEquipamentosLoc ] = useState(false);
    const [ showTecnicosLoc, setShowTecnicosLoc ] = useState(false);
    const [ showTransferirLoc, setShowTransferirLoc ] = useState(false);
    const [ showRelatorios, setShowRelatorios ] = useState(false);
    const [ showCheck, setShowCheck ] = useState(false);
    const [ showItem, setShowItem ] = useState(false);
    const [ item, setItem ] = useState({ SEI_CODIGO: '' });
    const [ hora, setHora ] = useState(null);            // linha das horas aberta (objeto vazio = nova)
    const [ envioEmail, setEnvioEmail ] = useState(null); // { inicial, anexos } do envio por e-mail aberto
    const [ clienteDiferente, setClienteDiferente ] = useState('S'); // PAR_SERVICOSCLIENTEDIFERENTE

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: servico,
        salvar,
        setOperacao,
        setRegistro: setServico,
        visualizar,
    } = useTabela('firenet/servicos', vazio, 'SER_CODIGO', 'CLI_NOME', transformarDados);

    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(servico, () => listar(pesquisa, true));
    const hEditar    = () => editar(servico);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }

    // /servicos/:id abre a OS direto.
    useEffect(() => {
        if (Number(id) > 0) visualizar(id);
        else listar(carregarPesquisa(), true);
        //eslint-disable-next-line
    },[id]);

    // parametros da empresa (o PAR_SERVICOSCLIENTEDIFERENTE vale tambem na edicao).
    useEffect(() => {
        buscarParametros().then((p) => { if (p) setClienteDiferente(p.PAR_SERVICOSCLIENTEDIFERENTE || 'S'); });
        //eslint-disable-next-line
    },[]);

    async function buscarParametros() {
        const formData = new FormData();
        formData.set('op', 'parametros');
        formData.set('empresa', empresaSelecionada.value);
        try {
            const response = await Api.post('firenet/servicos', formData);
            if (response.data.erro === 'S') throw response;
            return response.data.msg;
        } catch (error) {
            tratarCatch('Servicos parametros', error, logout);
            return null;
        }
    }

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    // OS nova com os padroes do AfterInsert da TBServicos do Firenet (op parametros): datas, andamento, tabela e o tecnico do usuario.
    async function novo() {
        const p = await buscarParametros();
        if (!p) return;
        setClienteDiferente(p.PAR_SERVICOSCLIENTEDIFERENTE || 'S');
        inserir({
            SER_DTENTRADA: p.SER_DTENTRADA || '',
            SER_DTPREVISAO: p.SER_DTPREVISAO || '',
            SER_ANDAMENTO: p.SER_ANDAMENTO || 'AGUARDANDO INICIO',
            SER_STATUS: 'A',
            SER_TABELAPRECO: p.SER_TABELAPRECO || '',
            SER_TECNICO: Number(p.SER_TECNICO) > 0 ? String(p.SER_TECNICO) : '',
            VEN_NOME: Number(p.SER_TECNICO) > 0 ? (p.VEN_NOME ?? '') : '',
        });
    }

    // atualiza a OS na tela e o valor/status na listagem.
    function mostrar(dados) {
        setServico(dados);
        setListagem(prev => prev.map(linha => linha.SER_CODIGO===dados.SER_CODIGO
            ? { ...linha, SER_STATUS: dados.SER_STATUS, SER_ANDAMENTO: dados.SER_ANDAMENTO, SER_VALORTOTAL: dados.SER_VALORTOTAL, SER_CLIENTE: dados.SER_CLIENTE, CLI_NOME: dados.CLI_NOME }
            : linha));
    }

    // opcoes que mudam a OS: confirma, chama a op e mostra a OS devolvida pelo Phill.
    async function executar(op, pergunta, campos = {}) {
        if (pergunta && !await PettMensagem.confirmar('Ordem de serviço', pergunta)) return null;
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('SER_CODIGO', servico.SER_CODIGO);
        for (const campo in campos) formData.set(campo, campos[campo] ?? '');
        try {
            PettMensagem.carregando('Processando...');
            const response = await Api.post('firenet/servicos', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            mostrar(response.data.msg);
            if (response.data.aviso) PettMensagem.sucesso('Yessss!', response.data.aviso);
            return response.data;
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Servicos ' + op, error, logout);
            return null;
        }
    }

    const finalizar        = () => executar('finalizar', 'Deseja finalizar esta ordem de serviço?');
    const reabrir          = () => executar('reabrir', 'Deseja reabrir esta ordem de serviço?');
    const atualizarValores = () => executar('atualizarvalores', 'Deseja atualizar os valores unitários dos itens pela tabela de preço da OS?');
    const excluirItens     = () => executar('excluiritens', 'Eliminar todos os itens desta ordem de serviço?');

    // BaixarOS1Click: gera o pedido de venda com os produtos da OS e marca a OS como baixada.
    // o aviso do Phill traz o numero do pedido gerado.
    const baixar = () => executar('baixar', 'Deseja baixar esta ordem de serviço? Será gerado um pedido de venda com os produtos da OS.');

    // TransferirOS1Click: a OS (e o equipamento) passam para outro cliente.
    async function transferirClose(data) {
        setShowTransferirLoc(false);
        if (data.LOC !== true) return;
        executar('transferir', 'Transferir a OS ' + servico.SER_CODIGO + ' para o cliente ' + data.CLI_CODIGO + ' - ' + data.CLI_NOME + '?', { CLI_CODIGO: data.CLI_CODIGO });
    }

    // EnviarOrdemDeServicoPorEmail1Click: o PDF A4 da OS e os campos do e-mail (op email).
    async function enviarEmail() {
        const formData = new FormData();
        formData.set('op', 'email');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('SER_CODIGO', servico.SER_CODIGO);
        PettMensagem.carregando('Processando...', 'Gerando o PDF da ordem de serviço...');
        try {
            const response = await Api.post('firenet/servicos', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            const dados = response.data.msg;
            const pdf = new File([base64ParaBytes(dados.PDF)], dados.NOMEPDF || ('OrdemServico' + servico.SER_CODIGO + '.pdf'), { type: 'application/pdf' });
            setEnvioEmail({ inicial: dados.EMAIL, anexos: [pdf] });
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Servicos email', error, logout);
        }
    }

    const aberta  = servico.SER_STATUS === 'A';
    const baixada = servico.SER_STATUS === 'B';

    const imprimirOS = (tipo) => imprimir({ op: 'imprimir', SER_CODIGO: servico.SER_CODIGO, TIPO: tipo });
    const menuImprimir = [
        { rotulo: 'Modelo padrão',         onClick: () => imprimirOS('') },
        { divisor: true },
        { rotulo: 'A5 retrato',            onClick: () => imprimirOS('A5RETRATO') },
        { rotulo: 'A5 paisagem',           onClick: () => imprimirOS('A5PAISAGEM') },
        { rotulo: 'A5 paisagem (2 vias)',  onClick: () => imprimirOS('A5PAISAGEM2') },
        { rotulo: 'A4 retrato',            onClick: () => imprimirOS('A4') },
    ];

    const menuOpcoes = [
        { rotulo: 'Finalizar OS',                          onClick: finalizar,        disabled: !aberta },
        { rotulo: 'Reabrir OS',                            onClick: reabrir,          disabled: aberta || baixada },
        { rotulo: 'Baixar OS (gerar pedido de venda)',     onClick: baixar,           disabled: baixada },
        { divisor: true },
        { rotulo: 'Transferir OS para outro cliente',      onClick: () => setShowTransferirLoc(true), disabled: baixada },
        { rotulo: 'Atualizar o Valor Unitário dos Itens',  onClick: atualizarValores, disabled: baixada || (servico.ITENS ?? []).length === 0 },
        { divisor: true },
        { rotulo: 'Checklist',                             onClick: () => setShowCheck(true) },
    ];

    // equipamento: com PAR_SERVICOSCLIENTEDIFERENTE='N', o localizador mostra so os do cliente da OS.
    const clienteEquipamentos = clienteDiferente === 'N' ? servico.SER_CLIENTE : '';

    function novoItem() {
        setItem({ SEI_CODIGO: '' });
        setShowItem(true);
    }

    function itemClose(dados) {
        if (dados && Object.keys(dados).length > 0) mostrar(dados);
        setShowItem(false);
        setItem({ SEI_CODIGO: '' });
    }

    function horaClose(dados) {
        if (dados) mostrar(dados);
        setHora(null);
    }

    function checkClose(dados) {
        if (dados) mostrar(dados);
        setShowCheck(false);
    }

    const bodyStatus = (rowData) => (
        <PettBadge variant={corStatus[rowData.SER_STATUS] ?? 'blue'}>{textoStatus[rowData.SER_STATUS] ?? rowData.SER_STATUS}</PettBadge>
    );

    const editando = operacao==="inserir" || operacao==="atualizar";

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Ordens de Serviço" linkBack="/">
            <PettButton caption="Localizar"  icone="search"      click={hListagem}                    condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"       icone="plus"        click={novo}                         condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Editar"     icone="pencil"      click={hEditar}                      condicional={operacao==="visualizar" && !baixada}/>
            <PettButton caption="Excluir"    icone="minus"       click={hExcluir}                     condicional={operacao==="visualizar" && !baixada}/>
            <PettButton caption="Imprimir"   icone="print"       menu={menuImprimir}                  condicional={operacao==="visualizar"}/>
            <PettButton caption="Relatórios" icone="print"       click={() => setShowRelatorios(true)} condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Opções"     icone="menu"        menu={menuOpcoes}                    condicional={operacao==="visualizar"}/>
            <PettButton caption="E-mail"     icone="paper_plane" click={enviarEmail}                  condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"     icone="checkmark"   click={hSalvar}                      condicional={editando}/>
            <PettButton caption="Cancelar"   icone="cancel"      click={cancelarInsercao}             condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"   icone="cancel"      click={cancelarEdicao}               condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={servico.SER_USUARIO} data={servico.SER_DTATUALIZACAO} hora={servico.SER_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-3">
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">OS: <span className="fw-bold">{servico.SER_CODIGO}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Status:&nbsp;
                            <PettIf condicional={!!servico.SER_STATUS}>
                                <PettBadge variant={corStatus[servico.SER_STATUS] ?? 'blue'}>{textoStatus[servico.SER_STATUS] ?? servico.SER_STATUS}</PettBadge>
                            </PettIf>
                        </div>
                        <div className="col-lg-3 col-md-4 col-sm-6 fs-6">Andamento: <span className="fw-bold">{servico.SER_ANDAMENTO}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Finalizada por: <span className="fw-bold">{servico.SER_FINALIZADOPOR}</span></div>
                        <div className="col-lg-3 col-md-4 col-sm-6 fs-6">Valor Total: <span className="fw-bold text-primary">{formatarMoedaStr(servico.SER_VALORTOTAL ?? 0)}</span></div>
                        <div className="col-lg-3 col-md-4 col-sm-6 fs-6">Valor Total RTC: <span className="fw-bold text-primary">{formatarMoedaStr(servico.SER_VALORTOTALRTC ?? 0)}</span></div>
                    </div>

                    <PettTab className="mb-5">
                        <PettTabPanel header="Geral">
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CLIENTE" name="SER_CLIENTE" value={servico.SER_CLIENTE} set={setServico} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setServico, mapaClientes)} readOnly={operacao!=="inserir"} disabled={operacao!=="inserir"}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME CLIENTE" name="CLI_NOME" value={servico.CLI_NOME} readOnly disabled/>
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="TÉCNICO" name="SER_TECNICO" value={servico.SER_TECNICO} set={setServico} keyfilter="int" onClick={() => setShowTecnicosLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setServico, mapaTecnicos)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME TÉCNICO" name="VEN_NOME" value={servico.VEN_NOME} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="EQUIPAMENTO" name="SER_EQUIPAMENTO" value={servico.SER_EQUIPAMENTO} set={setServico} keyfilter="int" onClick={() => setShowEquipamentosLoc(true)} onBlur={(e) => localizar(EQUIPAMENTOS, e.target.value, setServico, mapaEquipamentos)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="DESCRIÇÃO EQUIPAMENTO" name="EQP_DESCRICAO" value={servico.EQP_DESCRICAO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-4" label="MARCA" name="EQP_MARCA" value={servico.EQP_MARCA} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-4" label="MODELO" name="EQP_MODELO" value={servico.EQP_MODELO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-4" label="SÉRIE / PLACA" name="EQP_SERIE" value={servico.EQP_SERIE} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="ANDAMENTO" name="SER_ANDAMENTO" value={servico.SER_ANDAMENTO} set={setServico} options={selectAndamentoServico} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="TABELA DE PREÇO" name="SER_TABELAPRECO" value={servico.SER_TABELAPRECO} set={setServico} options={selectTabelaPreco} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="LOCALIZAÇÃO" name="SER_LOCALIZACAO" value={servico.SER_LOCALIZACAO} set={setServico} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="KM ATUAL" name="SER_KMATUAL" value={servico.SER_KMATUAL} set={setServico} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldDate size="col-lg-3 col-md-3 col-sm-6" label="DATA ENTRADA" name="SER_DTENTRADA" value={servico.SER_DTENTRADA} set={setServico} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDate size="col-lg-3 col-md-3 col-sm-6" label="DATA PREVISÃO" name="SER_DTPREVISAO" value={servico.SER_DTPREVISAO} set={setServico} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDate size="col-lg-3 col-md-3 col-sm-6" label="DATA TÉCNICO" name="SER_DTTECNICO" value={servico.SER_DTTECNICO} set={setServico} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDate size="col-lg-3 col-md-3 col-sm-6" label="DATA SAÍDA" name="SER_DTSAIDA" value={servico.SER_DTSAIDA} set={setServico} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-12" label="ACESSÓRIOS" name="SER_ACESSORIOS" value={servico.SER_ACESSORIOS} set={setServico} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldTextArea size="col-lg-6 col-12" label="DEFEITO RECLAMADO" name="SER_DEFEITO" value={servico.SER_DEFEITO} set={setServico} rows="5" readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldTextArea size="col-lg-6 col-12" label="CONSERTO REALIZADO" name="SER_CONSERTO" value={servico.SER_CONSERTO} set={setServico} rows="5" readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header="Itens">
                            <div className="box mb-1">
                                <PettIf condicional={operacao==="visualizar" && !baixada}>
                                    <div className="d-flex flex-wrap gap-1">
                                        <PettButton caption="Inserir Item" icone="plus" click={novoItem}/>
                                        <PettButton caption="Excluir Todos" icone="trash_can" click={excluirItens} condicional={(servico.ITENS ?? []).length > 0}/>
                                    </div>
                                </PettIf>
                                <PettIf condicional={operacao==="visualizar" && baixada}>
                                    <span className="ms-2">Esta ordem de serviço está baixada.</span>
                                </PettIf>
                                <PettIf condicional={editando}>
                                    <span className="ms-2">Salve ou Cancele as alterações antes de inserir/alterar itens.</span>
                                </PettIf>
                            </div>
                            <PettGrid className="mt-2" listagem={servico.ITENS ?? []} rowSelect={(linha) => { if (operacao==="visualizar") { setItem(linha); setShowItem(true); } }}>
                                <PettColumn field="SEI_SEQUENCIA" header="Seq" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="SEI_PRODUTO" header="Produto" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="SEI_DESCRICAO" header="Descrição"></PettColumn>
                                <PettColumn field="SEI_TIPO" header="Tipo" align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SEI_UNIDADE" header="Un." align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SEI_QUANTIDADE" header="Quantidade" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="SEI_VALORUNIT" header="Valor Unitário" body={(rowData) => formatarMoeda(rowData,'SEI_VALORUNIT')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="SEI_DESCVALOR" header="Desconto" body={(rowData) => formatarMoeda(rowData,'SEI_DESCVALOR')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="SEI_VALORTOTAL" header="Valor Total" body={(rowData) => formatarMoeda(rowData,'SEI_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
                            </PettGrid>
                        </PettTabPanel>

                        <PettTabPanel header="Horas">
                            <div className="box mb-1 d-flex flex-wrap gap-2 align-items-center">
                                <PettButton caption="Inserir Hora" icone="plus" click={() => setHora({})} condicional={operacao==="visualizar" && !baixada}/>
                                <span className="ms-2">Total de horas: <span className="fw-bold">{hhmm(servico.SER_TOTALHORAS)}</span></span>
                            </div>
                            <PettGrid className="mt-2" listagem={servico.HORAS ?? []} rowSelect={(linha) => { if (operacao==="visualizar") setHora(linha); }}>
                                <PettColumn field="SEH_DATA" header="Data" body={(rowData) => formatarDataStr2(rowData,'SEH_DATA')} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SEH_FUNCIONARIO" header="Funcionário" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="VEN_NOME" header="Nome"></PettColumn>
                                <PettColumn field="SEH_HORAINICIO" header="Início" body={(rowData) => hhmm(rowData.SEH_HORAINICIO)} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SEH_HORAFIM" header="Fim" body={(rowData) => hhmm(rowData.SEH_HORAFIM)} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SEH_TOTALHORAS" header="Total" body={(rowData) => hhmm(rowData.SEH_TOTALHORAS)} align="center" alignHeader="center"></PettColumn>
                            </PettGrid>
                        </PettTabPanel>

                        <PettTabPanel header="Checklist">
                            <div className="box mb-1">
                                <PettButton caption="Checklist" icone="pencil" click={() => setShowCheck(true)} condicional={operacao==="visualizar"}/>
                            </div>
                            <PettGrid className="mt-2" listagem={servico.CHECK ?? []}>
                                <PettColumn field="CKI_DESCRICAO" header="Descrição"></PettColumn>
                                <PettColumn field="SCK_STATUS" header="Status" body={badgeChecklist} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SCK_OBSERVACOES" header="Observações"></PettColumn>
                            </PettGrid>
                        </PettTabPanel>

                        <PettTabPanel header="Observações">
                            <div className="row g-1 mb-1">
                                <PettFieldTextArea size="col-12" label="OBSERVAÇÕES" name="SER_OBSERVACOES" value={servico.SER_OBSERVACOES} set={setServico} rows="8" readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header="Totais">
                            <div className="row g-1 mb-1">
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL PRODUTOS" name="SER_TOTALPRODUTOS" value={servico.SER_TOTALPRODUTOS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL SERVIÇOS" name="SER_TOTALSERVICOS" value={servico.SER_TOTALSERVICOS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL ITENS" name="SER_TOTALITENS" value={servico.SER_TOTALITENS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL BRUTO" name="SER_TOTALBRUTO" value={servico.SER_TOTALBRUTO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="% DESCONTO" name="SER_DESCPORC" value={servico.SER_DESCPORC} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="VALOR DESCONTO" name="SER_DESCVALOR" value={servico.SER_DESCVALOR} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="VALOR FRETE" name="SER_VALORFRETE" value={servico.SER_VALORFRETE} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="VALOR SEGURO" name="SER_VALORSEGURO" value={servico.SER_VALORSEGURO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="DESP. ACESSÓRIAS" name="SER_VALORDESPACES" value={servico.SER_VALORDESPACES} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="VALOR TOTAL" name="SER_VALORTOTAL" value={servico.SER_VALORTOTAL} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="CUSTO TOTAL" name="SER_CUSTOTOTAL" value={servico.SER_CUSTOTOTAL} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="LUCRO" name="SER_LUCROVALOR" value={servico.SER_LUCROVALOR} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="% COMISSÃO" name="SER_COMISSAO" value={servico.SER_COMISSAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL COMISSÃO" name="SER_TOTALCOMISSAO" value={servico.SER_TOTALCOMISSAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL ICMS" name="SER_TOTALICMS" value={servico.SER_TOTALICMS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL IPI" name="SER_TOTALIPI" value={servico.SER_TOTALIPI} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL ISS" name="SER_TOTALISS" value={servico.SER_TOTALISS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL TRIBUTOS" name="SER_TOTALTRIBUTOS" value={servico.SER_TOTALTRIBUTOS} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="DATA CADASTRO" name="SER_DTCADASTRO" value={formatarDataStr(servico.SER_DTCADASTRO)} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="ABERTA POR" name="SER_ABERTOPOR" value={servico.SER_ABERTOPOR} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="BAIXADA POR" name="SER_BAIXADOPOR" value={servico.SER_BAIXADOPOR} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="SENHA ONLINE" name="SER_SENHAONLINE" value={servico.SER_SENHAONLINE} readOnly disabled/>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header="Reforma Tributária">
                            <strong>Totais IBS/CBS/IS</strong>
                            <div className="row g-1 mb-3">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE IBS/CBS" name="SER_BASEIBSCBS" value={servico.SER_BASEIBSCBS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE IS" name="SER_BASEIS" value={servico.SER_BASEIS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL IS" name="SER_TOTALIS" value={servico.SER_TOTALIS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL OS (RTC)" name="SER_VALORTOTALRTC" value={servico.SER_VALORTOTALRTC} readOnly disabled/>
                            </div>
                            <strong>CBS</strong>
                            <div className="row g-1 mb-3">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="CRÉD. PRESUMIDO" name="SER_CBSCREDPRES" value={servico.SER_CBSCREDPRES} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="CRÉD. PRESUMIDO SUSP." name="SER_CBSCREDPRESSUS" value={servico.SER_CBSCREDPRESSUS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="DEVOLUÇÃO" name="SER_CBSDEVOLUCAO" value={servico.SER_CBSDEVOLUCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="DIFERIMENTO" name="SER_CBSDIFERIMENTO" value={servico.SER_CBSDIFERIMENTO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MONOFÁSICO" name="SER_CBSMONO" value={servico.SER_CBSMONO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MONOFÁSICO RETENÇÃO" name="SER_CBSMONORETENCAO" value={servico.SER_CBSMONORETENCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MONOFÁSICO RETIDO" name="SER_CBSMONORETIDO" value={servico.SER_CBSMONORETIDO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL CBS" name="SER_CBSVALOR" value={servico.SER_CBSVALOR} readOnly disabled/>
                            </div>
                            <strong>IBS</strong>
                            <div className="row g-1 mb-3">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="CRÉD. PRESUMIDO" name="SER_IBSCREDPRES" value={servico.SER_IBSCREDPRES} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="CRÉD. PRESUMIDO SUSP." name="SER_IBSCREDPRESSUS" value={servico.SER_IBSCREDPRESSUS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MUN. DEVOLUÇÃO" name="SER_IBSMUNDEVOLUCAO" value={servico.SER_IBSMUNDEVOLUCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MUN. DIFERIMENTO" name="SER_IBSMUNDIFERIMENTO" value={servico.SER_IBSMUNDIFERIMENTO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MUN. VALOR" name="SER_IBSMUNVALOR" value={servico.SER_IBSMUNVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="EST. DEVOLUÇÃO" name="SER_IBSUFDEVOLUCAO" value={servico.SER_IBSUFDEVOLUCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="EST. DIFERIMENTO" name="SER_IBSUFDIFERIMENTO" value={servico.SER_IBSUFDIFERIMENTO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="EST. VALOR" name="SER_IBSUFVALOR" value={servico.SER_IBSUFVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MONOFÁSICO" name="SER_IBSMONO" value={servico.SER_IBSMONO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MONOFÁSICO RETENÇÃO" name="SER_IBSMONORETENCAO" value={servico.SER_IBSMONORETENCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MONOFÁSICO RETIDO" name="SER_IBSMONORETIDO" value={servico.SER_IBSMONORETIDO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL IBS" name="SER_IBSVALOR" value={servico.SER_IBSVALOR} readOnly disabled/>
                            </div>
                        </PettTabPanel>
                    </PettTab>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-3 g-1">
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="DATA" name="DATA" value={pesquisa.DATA} set={setPesquisa} options={selectDataServico}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="DE" name="DATAINICIAL" value={pesquisa.DATAINICIAL} set={setPesquisa}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="ATÉ" name="DATAFINAL" value={pesquisa.DATAFINAL} set={setPesquisa}/>
                    <PettFieldText size="col-lg-1 col-md-3 col-sm-4" label="OS" name="SER_CODIGO" value={pesquisa.SER_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-3 col-md-6 col-sm-8" label="NOME CLIENTE" name="CLI_NOME" value={pesquisa.CLI_NOME} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="STATUS" name="SER_STATUS" value={pesquisa.SER_STATUS} set={setPesquisa} options={statusPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-3 col-sm-6" label="SÉRIE / PLACA" name="EQP_SERIE" value={pesquisa.EQP_SERIE} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-3 col-sm-6" label="MARCA" name="EQP_MARCA" value={pesquisa.EQP_MARCA} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-3 col-sm-6" label="MODELO" name="EQP_MODELO" value={pesquisa.EQP_MODELO} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-3 col-sm-6" label="LOCALIZAÇÃO" name="SER_LOCALIZACAO" value={pesquisa.SER_LOCALIZACAO} set={setPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar}/>
                    <PettButton caption="Limpar" icone="reset" click={reset}/>
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={(linha) => visualizar(linha.SER_CODIGO)}>
                    <PettColumn field="SER_CODIGO" header="OS" sortable></PettColumn>
                    <PettColumn field="SER_DTENTRADA" header="Entrada" body={(rowData) => formatarDataStr2(rowData,'SER_DTENTRADA')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="SER_DTPREVISAO" header="Previsão" body={(rowData) => formatarDataStr2(rowData,'SER_DTPREVISAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CLI_NOME" header="Cliente" sortable></PettColumn>
                    <PettColumn field="EQP_DESCRICAO" header="Equipamento" sortable></PettColumn>
                    <PettColumn field="EQP_SERIE" header="Série / Placa" sortable></PettColumn>
                    <PettColumn field="SER_STATUS" header="Status" body={bodyStatus} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="SER_ANDAMENTO" header="Andamento" sortable></PettColumn>
                    <PettColumn field="VEN_NOME" header="Técnico" sortable></PettColumn>
                    <PettColumn field="SER_VALORTOTAL" header="Valor Total" body={(rowData) => formatarMoeda(rowData,'SER_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro}/>
            </ColunaCentral>
        </PettIf>

        <Rodape />
        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { selecionar(data, setServico, mapaClientes); setShowClientesLoc(false); }}/>
        <ClientesLoc showModal={showTransferirLoc} onCloseModal={transferirClose}/>
        <EquipamentosLoc showModal={showEquipamentosLoc} cliente={clienteEquipamentos} onCloseModal={(data) => { selecionar(data, setServico, mapaEquipamentos); setShowEquipamentosLoc(false); }}/>
        <VendedoresLoc showModal={showTecnicosLoc} onCloseModal={(data) => { selecionar(data, setServico, mapaTecnicos); setShowTecnicosLoc(false); }}/>
        <PettIf condicional={showItem}>
            <ServicosItens showModal={showItem} onCloseModal={itemClose} servico={servico} item={item}/>
        </PettIf>
        <PettIf condicional={!!hora}>
            <ServicosHoras showModal={!!hora} onCloseModal={horaClose} servico={servico} hora={hora}/>
        </PettIf>
        <PettIf condicional={showCheck}>
            <ServicosCheck showModal={showCheck} onCloseModal={checkClose} servico={servico}/>
        </PettIf>
        <PettIf condicional={showRelatorios}>
            <ServicosRel showModal={showRelatorios} onCloseModal={() => setShowRelatorios(false)}
                cliente={operacao==="visualizar" ? servico.SER_CLIENTE : ''} nomeCliente={servico.CLI_NOME}/>
        </PettIf>
        <PettIf condicional={!!envioEmail}>
            <EmailsEnviar showModal={!!envioEmail} inicial={envioEmail?.inicial} anexosFixos={envioEmail?.anexos ?? []}
                onCloseModal={() => setEnvioEmail(null)}/>
        </PettIf>
    </>
}

export default Servicos;

//Atualizacoes:
//2026.11.29 - Criada a partir do FormTeleVendas do Firenet (rota firenet/televendas do Phill): atendimentos, quadro do cliente (saldo, atendimento fixo e historico), baixar, reabrir, transferir, fixar e reagendar os atrasados.
//2026.11.29 - Botao Relatorios (TelevendasRel: os 6 relatorios do TeleVendasRel do Firenet, rel01..rel06 do Phill).
//2026.12.02 - Vendedor do usuario (useVendedorUsuario): padrao do atendimento novo (op parametros) e do reagendar sem vendedor no filtro.
//2026.12.02 - Opcoes: Conversas no WhatsApp (abre o Atendimento com as conversas do cliente; o que for enviado fica ligado ao atendimento).
//2026.12.04 - Conversas no WhatsApp abre a rota /atendimentos (era /atendimento).
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldGroup } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMask } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettFieldView } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useLocalizar, MOTIVOS, VENDEDORES, VIAS } from '../../Hooks/useLocalizar';
import { useTabela } from '../../Hooks/useTabela';
import { useVendedorUsuario } from '../../Hooks/useVendedorUsuario';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import MotivosLoc from '../../Componentes/Localizadores/MotivosLoc';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import TelevendasRel from './TelevendasRel';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import ViasLoc from '../../Componentes/Localizadores/ViasLoc';
import { formatarDataStr, formatarDataStr2, formatarHora, formatarMoedaStr, tratarCatch } from '../../Funcoes';

const ENDPOINT = 'firenet/televendas';

const mapaVendedores = { TEV_VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };
const mapaMotivos    = { TEV_MOTIVO: 'MOT_CODIGO', MOT_DESCRICAO: 'MOT_DESCRICAO' };
const mapaVias       = { TEV_VIA: 'VIA_CODIGO', VIA_DESCRICAO: 'VIA_DESCRICAO' };

const pesquisaVazia = { TEV_CODIGO: '', CLI_NOME: '', TEV_STATUS: 'A', TEV_VENDEDOR: '', VEN_NOME: '', datainicial: '', datafinal: '' };

const vazio = {
    TEV_BAIXADOPOR: '',
    TEV_CLIENTE: '',
    TEV_CODIGO: '',
    TEV_DATA: '',
    TEV_DATABAIXA: '',
    TEV_DATAPROX: '',
    TEV_DEMODATA: '',
    TEV_DEMOHORA: '',
    TEV_DESCRICAO: '',
    TEV_DTCADASTRO: '',
    TEV_FIXA: 'N',
    TEV_HORAPROX: '',
    TEV_MOTIVO: '',
    TEV_OBSERVACOES: '',
    TEV_STATUS: 'A',
    TEV_TEMPERATURA: '',
    TEV_VENDA: '',
    TEV_VENDEDOR: '',
    TEV_VIA: '',
    CLI_NOME: '',
    MOT_DESCRICAO: '',
    VEN_NOME: '',
    VIA_DESCRICAO: '',
};

const selectStatus = [
    { value: 'A', label: 'ABERTO' },
    { value: 'B', label: 'BAIXADO' },
];

const selectStatusPesquisa = [
    { value: 'T', label: 'TODOS' },
    { value: 'A', label: 'ABERTOS' },
    { value: 'B', label: 'BAIXADOS' },
];

// as mesmas opcoes do DBComboBox3 do Firenet (o Phill calcula a TEV_TEMPERATURADATA pelos PAR_TEMPERATURAn).
const selectTemperaturas = [
    { value: '', label: '' },
    ...['01 - SUPER QUENTE', '02 - QUENTE', '03 - MORNO', '04 - FRIO', '05 - SUPER FRIO'].map(t => ({ value: t, label: t })),
];

// horas sem os milissegundos do DataSet.Serialize (hh:nn:ss.zzz), para o PettFieldMask.
const ajustarHoras = (dados) => ({ ...dados, TEV_HORAPROX: formatarHora(dados.TEV_HORAPROX), TEV_DEMOHORA: formatarHora(dados.TEV_DEMOHORA) });

const bodyStatus = (rowData) => <>
    <PettIf condicional={rowData.TEV_STATUS==='A'}>
        <PettBadge variant="blue">ABERTO</PettBadge>
    </PettIf>
    <PettIf condicional={rowData.TEV_STATUS==='B'}>
        <PettBadge variant="green">BAIXADO</PettBadge>
    </PettIf>
</>

// contato reagendado (atrasado que foi passado para hoje) sai em vermelho, como no grid do Firenet.
const bodyDataProx = (rowData) => (
    <span className={rowData.TEV_REAGENDADO==='S' ? 'text-danger fw-bold' : ''}>{formatarDataStr2(rowData,'TEV_DATAPROX')}</span>
);

function Televendas() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem(ENDPOINT, 'Televendas listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Televendas', pesquisaVazia);
    const [ cliente, setCliente ] = useState(null);
    const [ ligacoes, setLigacoes ] = useState(null);
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showMotivosLoc, setShowMotivosLoc ] = useState(false);
    const [ showViasLoc, setShowViasLoc ] = useState(false);
    const [ showRelatorios, setShowRelatorios ] = useState(false);
    // o VendedoresLoc serve para o vendedor do atendimento, o do filtro e o da transferencia.
    const [ destinoVendedores, setDestinoVendedores ] = useState('');
    const { vendedor: vendedorUsuario } = useVendedorUsuario();
    const navigate = useNavigate();

    const aposVisualizar = (dados) => {
        setTelevenda(prev => ajustarHoras(prev));
        carregarCliente(dados.TEV_CLIENTE);
    };

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: televenda,
        salvar,
        setOperacao,
        setRegistro: setTelevenda,
        visualizar,
    } = useTabela(ENDPOINT, vazio, 'TEV_CODIGO', 'CLI_NOME', null, aposVisualizar);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(televenda, () => { setCliente(null); listar(pesquisa, true); });
    const hEditar    = () => editar(televenda);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }
    const hCancelarInsercao = () => { cancelarInsercao(); setCliente(null); };

    useEffect(() => {
        listar(carregarPesquisa(), true);
    },[]);

    // barra de status do Firenet: ligacoes do vendedor na data do proximo contato.
    useEffect(() => {
        if (operacao==='listar' || !televenda.TEV_VENDEDOR || !televenda.TEV_DATAPROX) {
            setLigacoes(null);
            return;
        }
        let ativo = true;
        const formData = new FormData();
        formData.set('op','ligacoes');
        formData.set('empresa',empresaSelecionada.value);
        formData.set('TEV_VENDEDOR',televenda.TEV_VENDEDOR);
        formData.set('TEV_DATAPROX',televenda.TEV_DATAPROX);
        Api.post(ENDPOINT,formData)
            .then(response => {
                if (response.data.erro==='S') throw response;
                if (ativo) setLigacoes(Number(response.data.msg));
            })
            .catch(error => tratarCatch('Televendas ligacoes',error,logout));
        return () => { ativo = false; };
    },[operacao, televenda.TEV_VENDEDOR, televenda.TEV_DATAPROX]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    const onRowSelect = (event) => {
        visualizar(event.TEV_CODIGO);
    };

    // quadro "Cliente" do Firenet: contato, saldo devedor, atendimento fixo e historico.
    async function carregarCliente(codigo) {
        setCliente(null);
        if (!codigo) return;
        const formData = new FormData();
        formData.set('op','cliente');
        formData.set('empresa',empresaSelecionada.value);
        formData.set('CLI_CODIGO',codigo);
        try {
            const response = await Api.post(ENDPOINT,formData);
            if (response.data.erro==='S') throw response;
            setCliente(response.data.msg);
        } catch (error) {
            tratarCatch('Televendas cliente',error,logout);
        }
    }

    // como no Firenet, o atendimento novo comeca pelo cliente. O vendedor e o do usuario (op parametros) e, se ele nao
    // for vendedor, o do filtro.
    async function novoParaCliente(dadosCliente) {
        const formData = new FormData();
        formData.set('op','parametros');
        formData.set('empresa',empresaSelecionada.value);
        try {
            const response = await Api.post(ENDPOINT,formData);
            if (response.data.erro==='S') throw response;
            const padroes = response.data.msg;
            const doUsuario = Number(padroes.TEV_VENDEDOR) > 0;
            inserir({
                ...padroes,
                TEV_CLIENTE: dadosCliente.CLI_CODIGO,
                CLI_NOME: dadosCliente.CLI_NOME,
                TEV_VENDEDOR: doUsuario ? padroes.TEV_VENDEDOR : pesquisa.TEV_VENDEDOR,
                VEN_NOME: doUsuario ? padroes.VEN_NOME : pesquisa.VEN_NOME,
            });
            carregarCliente(dadosCliente.CLI_CODIGO);
        } catch (error) {
            tratarCatch('Televendas parametros',error,logout);
        }
    }

    function clientesLocClose(data) {
        setShowClientesLoc(false);
        if (data.LOC === true) novoParaCliente(data);
    }

    function vendedoresLocClose(data) {
        const destino = destinoVendedores;
        setDestinoVendedores('');
        if (destino==='registro')   selecionar(data, setTelevenda, mapaVendedores);
        if (destino==='pesquisa')   selecionar(data, setPesquisa, mapaVendedores);
        if (destino==='transferir' && data.LOC === true) {
            executar('transferir', televenda.TEV_CODIGO, 'Transferir atendimento?', 'Deseja realmente transferir este atendimento para '+data.VEN_NOME+'?', 'Atendimento transferido com sucesso.', { TEV_VENDEDOR: data.VEN_CODIGO });
        }
    }

    // atualiza a linha do atendimento na listagem depois de uma operacao.
    function atualizarNaListagem(registro) {
        setListagem(prev => prev.map(item => String(item.TEV_CODIGO)===String(registro.TEV_CODIGO) ? { ...item, ...registro } : item));
    }

    // operacoes que devolvem o atendimento atualizado (baixar, reabrir, transferir e fixar).
    async function executar(op, codigo, titulo, pergunta, mensagem, extras = {}) {
        if (pergunta) {
            const confirmou = await PettMensagem.confirmar(titulo, pergunta);
            if (!confirmou) return;
        }
        const formData = new FormData();
        formData.set('op',op);
        formData.set('empresa',empresaSelecionada.value);
        formData.set('TEV_CODIGO',codigo || '');
        Object.entries(extras).forEach(([campo, valor]) => formData.set(campo, valor ?? ''));
        try {
            const response = await Api.post(ENDPOINT,formData);
            if (response.data.erro==='S') throw response;
            const registro = response.data.msg;
            // o atendimento fixo pode nao ser o que esta aberto na tela.
            setTelevenda(prev => String(prev.TEV_CODIGO)===String(registro.TEV_CODIGO) ? ajustarHoras(registro) : prev);
            atualizarNaListagem(registro);
            carregarCliente(registro.TEV_CLIENTE);
            if (mensagem) PettMensagem.sucesso('Yessss!', mensagem);
        } catch (error) {
            tratarCatch('Televendas '+op,error,logout);
        }
    }

    const baixar  = () => executar('baixar',  televenda.TEV_CODIGO, 'Baixar atendimento?',  'Tem certeza que deseja baixar o atendimento '+televenda.TEV_CODIGO+'?',  'Atendimento baixado com sucesso.');
    const reabrir = () => executar('reabrir', televenda.TEV_CODIGO, 'Reabrir atendimento?', 'Tem certeza que deseja reabrir o atendimento '+televenda.TEV_CODIGO+'?', 'Atendimento reaberto com sucesso.');
    const fixar   = () => executar('fixar',   televenda.TEV_CODIGO, '', '', '', { FIXA: televenda.TEV_FIXA==='S' ? 'N' : 'S' });
    const desafixar = () => executar('fixar', cliente?.FIXA?.TEV_CODIGO, '', '', '', { FIXA: 'N' });

    // FormCreate do Firenet: os contatos abertos e atrasados do vendedor passam para hoje.
    // Vendedor: o do filtro ou, sem ele, o do usuario logado (no Firenet era sempre o do usuario).
    async function reagendar() {
        const alvo = pesquisa.TEV_VENDEDOR
            ? { codigo: pesquisa.TEV_VENDEDOR, nome: pesquisa.VEN_NOME }
            : (vendedorUsuario ? { codigo: vendedorUsuario.VEN_CODIGO, nome: vendedorUsuario.VEN_NOME } : null);
        if (!alvo) {
            PettMensagem.aviso('Reagendar','Informe o vendedor no filtro para reagendar os contatos atrasados dele.');
            return;
        }
        const confirmou = await PettMensagem.confirmar('Reagendar contatos?','Os contatos abertos e atrasados de '+(alvo.nome || 'vendedor '+alvo.codigo)+' serão reagendados para hoje. Confirma?');
        if (!confirmou) return;
        const formData = new FormData();
        formData.set('op','reagendar');
        formData.set('empresa',empresaSelecionada.value);
        formData.set('TEV_VENDEDOR',alvo.codigo);
        try {
            const response = await Api.post(ENDPOINT,formData);
            if (response.data.erro==='S') throw response;
            PettMensagem.sucesso('Yessss!',response.data.msg);
            listar(pesquisa, true);
        } catch (error) {
            tratarCatch('Televendas reagendar',error,logout);
        }
    }

    const baixado = televenda.TEV_STATUS==='B';

    // itens do botao Opcoes (menu Arquivo do FormTeleVendas e o popup do grid).
    const menuOpcoes = [
        { rotulo: 'Conversas no WhatsApp', onClick: () => navigate('/atendimentos?cliente='+televenda.TEV_CLIENTE+'&televendas='+televenda.TEV_CODIGO), disabled: !televenda.TEV_CLIENTE },
        { divisor: true },
        { rotulo: 'Baixar Atendimento',                          onClick: baixar,                                   disabled: baixado },
        { rotulo: 'Reabrir Atendimento',                          onClick: reabrir,                                  disabled: !baixado },
        { rotulo: 'Transferir atendimento para outro televenda',  onClick: () => setDestinoVendedores('transferir'), disabled: baixado },
        { divisor: true },
        { rotulo: televenda.TEV_FIXA==='S' ? 'Desafixar Atendimento' : 'Fixar Atendimento', onClick: fixar },
    ];

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Televendas" linkBack="/">
            <PettButton caption="Localizar"  icone="search"    click={hListagem}                       condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"       icone="plus"      click={() => setShowClientesLoc(true)}  condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"    icone="minus"     click={hExcluir}                        condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"     icone="pencil"    click={hEditar}                         condicional={operacao==="visualizar" && !baixado}/>
            <PettButton caption="Opções"     icone="menu"      menu={menuOpcoes}                       condicional={operacao==="visualizar"}/>
            <PettButton caption="Reagendar atrasados" icone="reset" click={reagendar}                  condicional={operacao==="listar"}/>
            <PettButton caption="Relatórios" icone="print"  click={() => setShowRelatorios(true)}   condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Salvar"     icone="checkmark" click={hSalvar}                         condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"   icone="cancel"    click={hCancelarInsercao}               condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"   icone="cancel"    click={cancelarEdicao}                  condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={televenda.TEV_USUARIO} data={televenda.TEV_DTATUALIZACAO} hora={televenda.TEV_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <PettIf condicional={cliente !== null}>
                        <strong>Cliente</strong>
                        <PettFieldGroup className="mb-3">
                            <PettFieldView size="col-lg-1 col-md-2 col-4" label="CÓDIGO" value={cliente?.CLI_CODIGO}/>
                            <PettFieldView size="col-lg-4 col-md-6 col-8" label="NOME" value={cliente?.CLI_NOME}/>
                            <PettFieldView size="col-lg-3 col-md-4 col-6" label="CONTATO" value={cliente?.CLI_CONTATO}/>
                            <PettFieldView size="col-lg-2 col-md-3 col-6" label="DT. NASC." value={formatarDataStr(cliente?.CLI_DTNASC)}/>
                            <PettFieldView size="col-lg-2 col-md-3 col-6" label="SALDO DEVEDOR">
                                <span className={Number(cliente?.SALDO) > 0 ? 'text-danger fw-bold' : ''}>{formatarMoedaStr(Number(cliente?.SALDO) || 0)}</span>
                            </PettFieldView>
                            <PettFieldView size="col-lg-2 col-md-3 col-6" label="FONE 1" value={cliente?.CLI_FONE1}/>
                            <PettFieldView size="col-lg-2 col-md-3 col-6" label="FONE 2" value={cliente?.CLI_FONE2}/>
                            <PettFieldView size="col-lg-2 col-md-3 col-6" label="FONE 3" value={cliente?.CLI_FONE3}/>
                            <PettFieldView size="col-lg-3 col-md-6 col-12" label="EMAIL">
                                <PettIf condicional={!!cliente?.CLI_EMAIL}>
                                    <a href={'mailto:'+cliente?.CLI_EMAIL}>{cliente?.CLI_EMAIL}</a>
                                </PettIf>
                            </PettFieldView>
                            <PettFieldView size="col-lg-3 col-md-6 col-12" label="CIDADE" value={cliente?.CLI_CIDADE ? cliente.CLI_CIDADE+(cliente.CLI_ESTADO ? ' / '+cliente.CLI_ESTADO : '') : ''}/>
                        </PettFieldGroup>
                        <PettIf condicional={operacao==="visualizar"}>
                            <div className="box shadow-sm mb-3">
                                <PettButton caption="Novo atendimento para este cliente" icone="plus" click={() => novoParaCliente(cliente)}/>
                            </div>
                        </PettIf>
                    </PettIf>

                    <strong>Atendimento</strong>
                    <div className="row g-1 mb-1 pt-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="TEV_CODIGO" value={televenda.TEV_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DT. CADASTRO" name="TEV_DTCADASTRO" value={formatarDataStr(televenda.TEV_DTCADASTRO)} readOnly disabled/>
                        <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="DATA" name="TEV_DATA" value={televenda.TEV_DATA} set={setTelevenda} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="STATUS" name="TEV_STATUS" value={televenda.TEV_STATUS} options={selectStatus} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA BAIXA" name="TEV_DATABAIXA" value={formatarDataStr(televenda.TEV_DATABAIXA)} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="BAIXADO POR" name="TEV_BAIXADOPOR" value={televenda.TEV_BAIXADOPOR} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-2 col-sm-4" label="VENDEDOR" name="TEV_VENDEDOR" value={televenda.TEV_VENDEDOR} set={setTelevenda} onClick={() => setDestinoVendedores('registro')} onBlur={(e) => localizar(VENDEDORES, e.target.value, setTelevenda, mapaVendedores)} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-4 col-sm-8" label="NOME VENDEDOR" name="VEN_NOME" value={televenda.VEN_NOME} readOnly disabled/>
                        <PettFieldLoc size="col-lg-2 col-md-2 col-sm-4" label="MOTIVO" name="TEV_MOTIVO" value={televenda.TEV_MOTIVO} set={setTelevenda} onClick={() => setShowMotivosLoc(true)} onBlur={(e) => localizar(MOTIVOS, e.target.value, setTelevenda, mapaMotivos)} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-4 col-sm-8" label="DESCRIÇÃO MOTIVO" name="MOT_DESCRICAO" value={televenda.MOT_DESCRICAO} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-2 col-sm-4" label="VIA DE CONTATO" name="TEV_VIA" value={televenda.TEV_VIA} set={setTelevenda} onClick={() => setShowViasLoc(true)} onBlur={(e) => localizar(VIAS, e.target.value, setTelevenda, mapaVias)} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-4 col-sm-8" label="DESCRIÇÃO VIA" name="VIA_DESCRICAO" value={televenda.VIA_DESCRICAO} readOnly disabled/>
                        <PettFieldDrop size="col-lg-3 col-md-3 col-sm-6" label="TEMPERATURA" name="TEV_TEMPERATURA" value={televenda.TEV_TEMPERATURA} set={setTelevenda} options={selectTemperaturas} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-3 col-md-3 col-sm-6" label="PEDIDO" name="TEV_VENDA" value={televenda.TEV_VENDA} set={setTelevenda} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="DATA PRÓX. CONTATO" name="TEV_DATAPROX" value={televenda.TEV_DATAPROX} set={setTelevenda} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldMask size="col-lg-2 col-md-3 col-sm-6" label="HORA PRÓX. CONTATO" name="TEV_HORAPROX" value={televenda.TEV_HORAPROX} set={setTelevenda} mask="99:99:99" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="DEMO DATA" name="TEV_DEMODATA" value={televenda.TEV_DEMODATA} set={setTelevenda} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldMask size="col-lg-2 col-md-3 col-sm-6" label="DEMO HORA" name="TEV_DEMOHORA" value={televenda.TEV_DEMOHORA} set={setTelevenda} mask="99:99:99" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-12 col-sm-12" label="DESCRIÇÃO" name="TEV_DESCRICAO" value={televenda.TEV_DESCRICAO} set={setTelevenda} length={50} upper readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldTextArea size="col-12" label="OBSERVAÇÕES" name="TEV_OBSERVACOES" value={televenda.TEV_OBSERVACOES} set={setTelevenda} rows={4} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <PettIf condicional={ligacoes !== null}>
                        <div className="small mb-3">Ligações do vendedor para {formatarDataStr(televenda.TEV_DATAPROX)}: <strong>{ligacoes}</strong></div>
                    </PettIf>

                    <PettIf condicional={!!cliente?.FIXA}>
                        <strong>Atendimento fixo do cliente</strong>
                        <PettFieldGroup className="mb-2">
                            <PettFieldView size="col-lg-1 col-md-2 col-4" label="CÓDIGO" value={cliente?.FIXA?.TEV_CODIGO}/>
                            <PettFieldView size="col-lg-2 col-md-2 col-4" label="DATA" value={formatarDataStr(cliente?.FIXA?.TEV_DATA)}/>
                            <PettFieldView size="col-lg-2 col-md-2 col-4" label="PRÓX. CONTATO" value={formatarDataStr(cliente?.FIXA?.TEV_DATAPROX)}/>
                            <PettFieldView size="col-lg-3 col-md-6 col-12" label="DESCRIÇÃO" value={cliente?.FIXA?.TEV_DESCRICAO}/>
                            <PettFieldView size="col-lg-2 col-md-3 col-6" label="MOTIVO" value={cliente?.FIXA?.MOT_DESCRICAO}/>
                            <PettFieldView size="col-lg-2 col-md-3 col-6" label="VENDEDOR" value={cliente?.FIXA?.VEN_NOME}/>
                        </PettFieldGroup>
                        <PettIf condicional={operacao==="visualizar"}>
                            <div className="box shadow-sm mb-3">
                                <PettButton caption="Abrir" icone="search" click={() => visualizar(cliente?.FIXA?.TEV_CODIGO)}/>
                                <PettButton caption="Desafixar" icone="cancel" click={desafixar}/>
                            </div>
                        </PettIf>
                    </PettIf>

                    <PettIf condicional={(cliente?.HISTORICO?.length ?? 0) > 0}>
                        <strong>Atendimentos do cliente</strong>
                        <PettGrid className="mt-1 mb-5" listagem={cliente?.HISTORICO} rowSelect={(row) => { if (operacao==="visualizar") visualizar(row.TEV_CODIGO); }}>
                            <PettColumn field="TEV_CODIGO" header="Código" sortable></PettColumn>
                            <PettColumn field="TEV_DATA" header="Data" body={(rowData) => formatarDataStr2(rowData,'TEV_DATA')} sortable align="center" alignHeader="center"></PettColumn>
                            <PettColumn field="TEV_DATAPROX" header="Próx. Contato" body={bodyDataProx} sortable align="center" alignHeader="center"></PettColumn>
                            <PettColumn field="TEV_DESCRICAO" header="Descrição" sortable></PettColumn>
                            <PettColumn field="MOT_DESCRICAO" header="Motivo" sortable></PettColumn>
                            <PettColumn field="TEV_STATUS" header="Status" body={bodyStatus} sortable align="center" alignHeader="center"></PettColumn>
                            <PettColumn field="VEN_NOME" header="Vendedor" sortable></PettColumn>
                        </PettGrid>
                    </PettIf>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="CÓDIGO" name="TEV_CODIGO" value={pesquisa.TEV_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-6 col-sm-8" label="CLIENTE" name="CLI_NOME" value={pesquisa.CLI_NOME} set={setPesquisa} upper/>
                    <PettFieldDrop size="col-lg-2 col-md-4 col-sm-4" label="STATUS" name="TEV_STATUS" value={pesquisa.TEV_STATUS} set={setPesquisa} options={selectStatusPesquisa}/>
                    <PettFieldLoc size="col-lg-1 col-md-2 col-sm-4" label="VENDEDOR" name="TEV_VENDEDOR" value={pesquisa.TEV_VENDEDOR} set={setPesquisa} onClick={() => setDestinoVendedores('pesquisa')} onBlur={(e) => localizar(VENDEDORES, e.target.value, setPesquisa, mapaVendedores)} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-6 col-sm-8" label="NOME VENDEDOR" name="VEN_NOME" value={pesquisa.VEN_NOME} readOnly disabled/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="PRÓX. CONTATO DE" name="datainicial" value={pesquisa.datainicial} set={setPesquisa}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="PRÓX. CONTATO ATÉ" name="datafinal" value={pesquisa.datafinal} set={setPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="TEV_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="TEV_DATAPROX" header="Próx. Contato" body={bodyDataProx} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="TEV_HORAPROX" header="Hora" body={(rowData) => formatarHora(rowData.TEV_HORAPROX)} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CLI_NOME" header="Cliente" sortable></PettColumn>
                    <PettColumn field="TEV_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="MOT_DESCRICAO" header="Motivo" sortable></PettColumn>
                    <PettColumn field="TEV_TEMPERATURA" header="Temperatura" sortable></PettColumn>
                    <PettColumn field="TEV_STATUS" header="Status" body={bodyStatus} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="VEN_NOME" header="Vendedor" sortable></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />

        <PettIf condicional={showClientesLoc}>
            <ClientesLoc showModal={showClientesLoc} onCloseModal={clientesLocClose}/>
        </PettIf>
        <PettIf condicional={destinoVendedores !== ''}>
            <VendedoresLoc showModal={destinoVendedores !== ''} onCloseModal={vendedoresLocClose}/>
        </PettIf>
        <PettIf condicional={showMotivosLoc}>
            <MotivosLoc showModal={showMotivosLoc} onCloseModal={(data) => { selecionar(data, setTelevenda, mapaMotivos); setShowMotivosLoc(false); }}/>
        </PettIf>
        <PettIf condicional={showViasLoc}>
            <ViasLoc showModal={showViasLoc} onCloseModal={(data) => { selecionar(data, setTelevenda, mapaVias); setShowViasLoc(false); }}/>
        </PettIf>
        <PettIf condicional={showRelatorios}>
            <TelevendasRel showModal={showRelatorios} onCloseModal={() => setShowRelatorios(false)}/>
        </PettIf>
    </>
}

export default Televendas;

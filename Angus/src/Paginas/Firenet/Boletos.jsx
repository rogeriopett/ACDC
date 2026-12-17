//Atualizacoes:
//2026.12.01 - Criada a partir do FormBoletos do Firenet (rota firenet/boletos do Phill): cadastro, itens, baixar, estornar, cancelar,
//             multa e juros, impressao do boleto e relatorios. Remessa, retorno, API, e-mail, WhatsApp, EDI e Selecionar ficam para depois.
//2026.12.01 - Botao API do Banco: abre a tela BoletosAPI (/boletosapi).
//2026.12.01 - Botao WhatsApp: envia o PDF do boleto para o cliente pelo WhatsApp da empresa (WhatsAppEnviar, op enviarboleto).
//2026.12.08 - Botao Enviar (menu): boleto por e-mail (op email: EmailsEnviar com o PDF anexado) e por WhatsApp (op whatsapp: mensagem do
//             PAR_BOLETOSZAPASSUNTO), como o EnviarBoletoPorEmail1Click/EnviarBoletoPorWhatsApp1Click do FormBoletos do Firenet.
//2026.12.08 - Botao Selecionar: abre o BoletosSelecionar (FormBoletosSelecionar do Firenet: imprimir e enviar varios boletos).
//2026.12.17 - Badge do Bootstrap (span com className="badge") trocado pelo PettBadge.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIcon } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettTab } from 'pett-componentes';
import { PettTabPanel } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useLocalizar, CLIENTES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import BoletosBaixar from './BoletosBaixar';
import BoletosItens from './BoletosItens';
import BoletosRel from './BoletosRel';
import BoletosSelecionar from './BoletosSelecionar';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ColunaCentral from '../../Componentes/ColunaCentral';
import ContasLoc from '../../Componentes/Localizadores/ContasLoc';
import EmailsEnviar from './EmailsEnviar';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import WhatsAppEnviar from '../../Componentes/WhatsAppEnviar';
import { selectAceite, selectDescontoBoleto, selectEspecieDoc, selectMoraTipo, selectMultaTipo, selectProtestoTipo, selectSimNao, selectStatusBoletos } from '../../Combox';
import { base64ParaBytes, formatarDataFb, formatarDataStr, formatarDataStr2, formatarMoeda, formatarMoedaStr, tratarCatch } from '../../Funcoes';

const mapaClientes = { BOL_CLIENTE: 'CLI_CODIGO', BOL_NOME: 'CLI_NOME' };

const statusPesquisa = [{ value: '', label: 'TODOS' }, ...selectStatusBoletos];
const tipoDataPesquisa = [{ value: 'VENCIMENTO', label: 'VENCIMENTO' }, { value: 'CADASTRO', label: 'CADASTRO' }];

const pesquisaVazia = { BOL_CODIGO: '', BOL_NOSSONUMERO: '', BOL_CLIENTE: '', BOL_NOME: '', BOL_STATUS: '', TIPODATA: 'VENCIMENTO', datainicial: '', datafinal: '' };

// padroes do AfterInsert da TBBoletos do Firenet (o Phill grava os mesmos).
const vazio = {
    BOL_CODIGO: '',
    BOL_DTCADASTRO: '',
    BOL_STATUS: 'A',
    BOL_CLIENTE: '',
    BOL_NOME: '',
    BOL_CONTA: '',
    CON_NOME: '',
    BOL_DTVENCIMENTO: formatarDataFb(new Date()),
    BOL_VALORBOLETO: 0,
    BOL_VALORITENS: 0,
    BOL_VALORJUROS: 0,
    BOL_VALORMULTA: 0,
    BOL_VALORTOTAL: 0,
    BOL_VALORPAGO: 0,
    BOL_ACEITE: 'N',
    BOL_CARTEIRA: '',
    BOL_CARTEIRACOD: '',
    BOL_ESPECIE: '',
    BOL_ESPECIEDOC: '',
    BOL_MODALIDADE: '',
    BOL_DTJUROSAPOS: '',
    BOL_MORAJUROS: 0,
    BOL_MORACODIGO: '',
    BOL_MORATIPO: '',
    BOL_MULTA: 0,
    BOL_MULTATIPO: '',
    BOL_DIASPROTESTO: 0,
    BOL_PROTESTOCODIGO: '',
    BOL_PROTESTOTIPO: '',
    BOL_DIASBAIXA: 0,
    BOL_BAIXACODIGO: '',
    BOL_INSTRUCAO1: '',
    BOL_INSTRUCAO2: '',
    BOL_INSTRUCAO3: '',
    BOL_INSTRUCAO4: '',
    BOL_INSTRUCAO5: '',
    BOL_LOCALPAGTO: '',
    BOL_OBSERVACOES: '',
    BOL_DESCTIPO: '0 - SEM DESCONTO',
    BOL_DESCPORC: 0,
    BOL_DESCVALOR: 0,
    BOL_DTDESCONTO: '',
    ITENS: [],
};

// Campos enviados ao salvar (os digitados no FormBoletos). Os do cliente e da conta o Phill copia do cadastro.
const transformarDados = (dados) => ({
    BOL_CODIGO: dados.BOL_CODIGO || '',
    BOL_CLIENTE: dados.BOL_CLIENTE || '',
    BOL_CONTA: dados.BOL_CONTA || '',
    BOL_DTVENCIMENTO: formatarDataFb(dados.BOL_DTVENCIMENTO),
    BOL_VALORBOLETO: dados.BOL_VALORBOLETO ?? 0,
    BOL_ACEITE: dados.BOL_ACEITE || '',
    BOL_CARTEIRA: dados.BOL_CARTEIRA || '',
    BOL_CARTEIRACOD: dados.BOL_CARTEIRACOD ?? '',
    BOL_ESPECIE: dados.BOL_ESPECIE || '',
    BOL_ESPECIEDOC: dados.BOL_ESPECIEDOC || '',
    BOL_MODALIDADE: dados.BOL_MODALIDADE ?? '',
    BOL_DTJUROSAPOS: formatarDataFb(dados.BOL_DTJUROSAPOS),
    BOL_MORAJUROS: dados.BOL_MORAJUROS ?? 0,
    BOL_MORACODIGO: dados.BOL_MORACODIGO || '',
    BOL_MORATIPO: dados.BOL_MORATIPO || '',
    BOL_MULTA: dados.BOL_MULTA ?? 0,
    BOL_MULTATIPO: dados.BOL_MULTATIPO || '',
    BOL_DIASPROTESTO: dados.BOL_DIASPROTESTO ?? '',
    BOL_PROTESTOCODIGO: dados.BOL_PROTESTOCODIGO ?? '',
    BOL_PROTESTOTIPO: dados.BOL_PROTESTOTIPO || '',
    BOL_DIASBAIXA: dados.BOL_DIASBAIXA ?? '',
    BOL_BAIXACODIGO: dados.BOL_BAIXACODIGO ?? '',
    BOL_INSTRUCAO1: dados.BOL_INSTRUCAO1 || '',
    BOL_INSTRUCAO2: dados.BOL_INSTRUCAO2 || '',
    BOL_INSTRUCAO3: dados.BOL_INSTRUCAO3 || '',
    BOL_INSTRUCAO4: dados.BOL_INSTRUCAO4 || '',
    BOL_INSTRUCAO5: dados.BOL_INSTRUCAO5 || '',
    BOL_LOCALPAGTO: dados.BOL_LOCALPAGTO || '',
    BOL_OBSERVACOES: dados.BOL_OBSERVACOES || '',
    BOL_DESCTIPO: dados.BOL_DESCTIPO || '',
    BOL_DESCPORC: dados.BOL_DESCPORC ?? 0,
    BOL_DESCVALOR: dados.BOL_DESCVALOR ?? 0,
    BOL_DTDESCONTO: formatarDataFb(dados.BOL_DTDESCONTO),
});

const textoStatus = { A: 'ABERTO', B: 'BAIXADO', C: 'CANCELADO' };
const corStatus = { A: 'blue', B: 'green', C: 'red' };

const bodyStatus = (rowData) => (
    <PettBadge variant={corStatus[rowData.BOL_STATUS] || 'gray'}>{textoStatus[rowData.BOL_STATUS] || rowData.BOL_STATUS}</PettBadge>
);

function Boletos() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const navigate = useNavigate();
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/boletos', 'Boletos imprimir');
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/boletos', 'Boletos listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Boletos', pesquisaVazia);
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showContasLoc, setShowContasLoc ] = useState(false);
    const [ showItens, setShowItens ] = useState(false);
    const [ showBaixar, setShowBaixar ] = useState(false);
    const [ showRelatorios, setShowRelatorios ] = useState(false);
    const [ envioWhatsApp, setEnvioWhatsApp ] = useState(null); // { BOL_CLIENTE, MENSAGEM } do envio por WhatsApp aberto
    const [ envioEmail, setEnvioEmail ] = useState(null);       // { inicial, anexos } do envio por e-mail aberto
    const [ showSelecionar, setShowSelecionar ] = useState(false);
    const [ aba, setAba ] = useState(0);
    const [ contaAplicada, setContaAplicada ] = useState('');

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: boleto,
        salvar,
        setOperacao,
        setRegistro: setBoleto,
        visualizar,
    } = useTabela('firenet/boletos', vazio, 'BOL_CODIGO', 'BOL_NOME', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(boleto, () => listar(pesquisa, true));
    const hEditar    = () => editar(boleto);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }

    useEffect(() => {
        listar(carregarPesquisa(), true);
    },[]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    const onRowSelect = (event) => {
        setAba(0);
        visualizar(event.BOL_CODIGO);
    };

    const aberto = boleto.BOL_STATUS === 'A';
    const itens = boleto.ITENS || [];

    // conta cujos padroes ja estao no registro: a do boleto na edicao, nenhuma na inclusao.
    useEffect(() => {
        if (operacao === 'atualizar') setContaAplicada(String(boleto.BOL_CONTA ?? ''));
        if (operacao === 'inserir') setContaAplicada('');
    }, [operacao]);

    // padroes da conta (DBEdit15Exit do FormBoletos): trazidos so quando a conta muda; o usuario pode alterar depois.
    async function aplicarConta(codigo) {
        if (!codigo || String(codigo) === contaAplicada) return;
        const formData = new FormData();
        formData.set('op', 'conta');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('CON_CODIGO', codigo);
        try {
            const response = await Api.post('firenet/boletos', formData);
            if (response.data.erro === 'S') throw response;
            setBoleto(prev => ({ ...prev, ...response.data.msg }));
            setContaAplicada(String(codigo));
        } catch (error) {
            setBoleto(prev => ({ ...prev, BOL_CONTA: '', CON_NOME: '' }));
            tratarCatch('Boletos conta', error, logout);
        }
    }

    // operacoes que devolvem o boleto atualizado (baixar, estornar, cancelar, multa e juros, itens).
    async function executar(op, campos, localErro) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('BOL_CODIGO', boleto.BOL_CODIGO);
        Object.entries(campos || {}).forEach(([campo, valor]) => formData.set(campo, valor ?? ''));
        PettMensagem.carregando('Processando...', 'Aguarde...');
        try {
            const response = await Api.post('firenet/boletos', formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            setBoleto(response.data.msg);
            if (response.data.aviso) PettMensagem.sucesso('Yessss!', response.data.aviso);
            return true;
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch(localErro, error, logout);
            return false;
        }
    }

    async function estornar() {
        const confirmou = await PettMensagem.confirmar('Estornar a baixa?', 'Deseja estornar a baixa do boleto '+boleto.BOL_CODIGO+'? As contas a receber voltam a ficar em aberto e o valor pago sai do fluxo de caixa.');
        if (confirmou) executar('estornar', {}, 'Boletos estornar');
    }

    async function cancelarBoleto() {
        const confirmou = await PettMensagem.confirmar('Cancelar boleto?', 'Deseja realmente cancelar o boleto '+boleto.BOL_CODIGO+'?');
        if (!confirmou) return;
        const contas = await PettMensagem.confirmar('Contas a receber', 'Deseja cancelar também as contas a receber associadas a este boleto? Somente as que estão em aberto serão canceladas.');
        executar('cancelar', { CANCELARCONTAS: contas ? 'S' : 'N' }, 'Boletos cancelar');
    }

    async function calcularJuros() {
        const confirmou = await PettMensagem.confirmar('Calcular multa e juros?', 'Calcula a multa e os juros até hoje e grava no boleto '+boleto.BOL_CODIGO+'.');
        if (confirmou) executar('calcularjuros', {}, 'Boletos calcularjuros');
    }

    async function excluirItem(item) {
        const confirmou = await PettMensagem.confirmar('Eliminar item?', 'Eliminar a conta a receber '+item.BOI_RECEBER+' do boleto?');
        if (confirmou) executar('excluiritens', { BOI_CODIGO: item.BOI_CODIGO }, 'Boletos excluiritens');
    }

    async function excluirTodos() {
        const confirmou = await PettMensagem.confirmar('Eliminar todos?', 'Eliminar todos os itens do boleto?');
        if (confirmou) executar('excluiritens', {}, 'Boletos excluiritens');
    }

    const imprimirBoleto = (recibo) => imprimir({ op: 'imprimir', BOL_CODIGO: boleto.BOL_CODIGO, RECIBO: recibo });

    // mensagem padrao do envio por WhatsApp (vai como legenda do PDF; o usuario pode editar).
    const mensagemWhatsApp = () => {
        let texto = 'Olá, ' + (boleto.BOL_NOME || '') + '!\n' +
            'Segue o boleto ' + boleto.BOL_CODIGO + ' no valor de ' + formatarMoedaStr(boleto.BOL_VALORTOTAL ?? 0) +
            ', com vencimento em ' + formatarDataStr(boleto.BOL_DTVENCIMENTO) + '.';
        if (boleto.BOL_LINHADIGITAVEL) texto += '\n\nLinha digitável:\n' + boleto.BOL_LINHADIGITAVEL;
        if (boleto.BOL_QRCODEPIX) texto += '\n\nPix copia e cola:\n' + boleto.BOL_QRCODEPIX;
        return texto;
    };

    // ###### ENVIO POR E-MAIL E WHATSAPP ######
    // EnviarBoletoPorEmail1Click/EnviarBoletoPorWhatsApp1Click do Firenet: o Phill monta o e-mail (conta do vendedor do usuario,
    // PAR_BOLETOSEMAILASSUNTO, e-mails do cliente e o PDF do boleto) e a mensagem do WhatsApp (PAR_BOLETOSZAPASSUNTO).
    async function chamarEnvio(op) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('BOL_CODIGO', boleto.BOL_CODIGO);
        const response = await Api.post('firenet/boletos', formData);
        if (response.data.erro === 'S') throw response;
        return response.data.msg;
    }

    async function enviarEmail() {
        PettMensagem.carregando('Processando...', 'Preparando o e-mail com o boleto...');
        try {
            const msg = await chamarEnvio('email');
            PettMensagem.fechar();
            const anexos = (msg.ANEXOS ?? []).map(a => new File([base64ParaBytes(a.ARQUIVO)], a.NOME, { type: a.TIPO }));
            setEnvioEmail({ inicial: msg.EMAIL, anexos });
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Boletos email', error, logout);
        }
    }

    async function enviarWhatsApp() {
        try {
            const msg = await chamarEnvio('whatsapp');
            // sem o assunto padrao (PAR_BOLETOSZAPASSUNTO), a mensagem montada aqui (valor, vencimento, linha digitavel e Pix).
            setEnvioWhatsApp({ BOL_CLIENTE: msg.BOL_CLIENTE ?? boleto.BOL_CLIENTE, MENSAGEM: msg.MENSAGEM || mensagemWhatsApp() });
        } catch (error) {
            tratarCatch('Boletos whatsapp', error, logout);
        }
    }

    const menuEnviar = [
        { rotulo: 'Boleto por e-mail', onClick: enviarEmail },
        { rotulo: 'Boleto por WhatsApp', onClick: enviarWhatsApp },
    ];

    const bodyExcluirItem = (rowData) => (
        <PettIf condicional={aberto && operacao==='visualizar'}>
            <span role="button" title="Eliminar item" onClick={(e) => { e.stopPropagation(); excluirItem(rowData); }}><PettIcon name="trash" size="18"/></span>
        </PettIf>
    );

    const campos = disableFields;

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Boletos" linkBack="/">
            <PettButton caption="Localizar"     icone="search"      click={hListagem}                    condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"          icone="plus"        click={() => { setAba(0); inserir(); }} condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"       icone="minus"       click={hExcluir}                     condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"        icone="pencil"      click={hEditar}                      condicional={operacao==="visualizar" && aberto}/>
            <PettButton caption="Imprimir"      icone="print"       condicional={operacao==="visualizar"} menu={[
                { rotulo: 'Imprimir boleto', onClick: () => imprimirBoleto('') },
                { rotulo: 'Boleto com recibo de entrega', onClick: () => imprimirBoleto('S') },
                { rotulo: 'Boleto sem recibo de entrega', onClick: () => imprimirBoleto('N') },
            ]}/>
            <PettButton caption="Enviar"        icone="paper_plane" menu={menuEnviar}                    condicional={operacao==="visualizar" && aberto}/>
            <PettButton caption="Baixar"        icone="flash_green" click={() => setShowBaixar(true)}    condicional={operacao==="visualizar" && aberto}/>
            <PettButton caption="Estornar"      icone="undo"        click={estornar}                     condicional={operacao==="visualizar" && boleto.BOL_STATUS==='B'}/>
            <PettButton caption="Cancelar Boleto" icone="cancel"    click={cancelarBoleto}               condicional={operacao==="visualizar" && aberto}/>
            <PettButton caption="Multa e Juros" icone="reset"       click={calcularJuros}                condicional={operacao==="visualizar" && aberto}/>
            <PettButton caption="Relatórios"    icone="print"       click={() => setShowRelatorios(true)} condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Selecionar"    icone="todo"        click={() => setShowSelecionar(true)} condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="API do Banco"  icone="paper_plane" click={() => navigate('/boletosapi')} condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Salvar"        icone="checkmark"   click={hSalvar}                      condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"      icone="cancel"      click={cancelarInsercao}             condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"      icone="cancel"      click={cancelarEdicao}               condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={boleto.BOL_USUARIO} data={boleto.BOL_DTATUALIZACAO} hora={boleto.BOL_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="CÓDIGO" name="BOL_CODIGO" value={boleto.BOL_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-2 col-sm-4" label="DATA CADASTRO" name="BOL_DTCADASTRO" value={formatarDataStr(boleto.BOL_DTCADASTRO)} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-2 col-sm-4" label="STATUS" name="BOL_STATUS" value={boleto.BOL_STATUS} options={selectStatusBoletos} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="BAIXADO POR" name="BOL_BAIXADOPOR" value={boleto.BOL_BAIXADOPOR} readOnly disabled/>
                        <PettFieldDrop size="col-lg-1 col-md-3 col-sm-6" label="REMESSA" name="BOL_GEROUREMESSA" value={boleto.BOL_GEROUREMESSA} options={selectSimNao} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-1 col-md-2 col-sm-4" label="CLIENTE" name="BOL_CLIENTE" value={boleto.BOL_CLIENTE} set={setBoleto} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setBoleto, mapaClientes)} readOnly={campos} disabled={campos}/>
                        <PettFieldText size="col-lg-5 col-md-6 col-sm-8" label="NOME CLIENTE" name="BOL_NOME" value={boleto.BOL_NOME} readOnly disabled/>
                        <PettFieldLoc size="col-lg-1 col-md-2 col-sm-4" label="CONTA" name="BOL_CONTA" value={boleto.BOL_CONTA} set={setBoleto} keyfilter="int" onClick={() => setShowContasLoc(true)} onBlur={(e) => aplicarConta(e.target.value)} readOnly={campos} disabled={campos}/>
                        <PettFieldText size="col-lg-5 col-md-6 col-sm-8" label="NOME CONTA" name="CON_NOME" value={boleto.CON_NOME} readOnly disabled/>
                    </div>

                    <PettTab className="mt-3" activeIndex={aba} onTabChange={setAba}>
                        <PettTabPanel header="Geral">
                            <div className="row g-1 mb-1">
                                <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="VENCIMENTO" name="BOL_DTVENCIMENTO" value={boleto.BOL_DTVENCIMENTO} set={setBoleto} readOnly={campos} disabled={campos}/>
                                <PettFieldMoney size="col-lg-2 col-md-3 col-sm-6" label="VALOR BOLETO" name="BOL_VALORBOLETO" value={boleto.BOL_VALORBOLETO} set={setBoleto} readOnly={campos} disabled={campos}/>
                                <PettFieldMoney size="col-lg-2 col-md-3 col-sm-6" label="VALOR ITENS" name="BOL_VALORITENS" value={boleto.BOL_VALORITENS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-3 col-sm-6" label="VALOR MULTA" name="BOL_VALORMULTA" value={boleto.BOL_VALORMULTA} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-3 col-sm-6" label="VALOR JUROS" name="BOL_VALORJUROS" value={boleto.BOL_VALORJUROS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-3 col-sm-6" label="VALOR TOTAL" name="BOL_VALORTOTAL" value={boleto.BOL_VALORTOTAL} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-3">
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA PAGAMENTO" name="BOL_DTPAGAMENTO" value={formatarDataStr(boleto.BOL_DTPAGAMENTO)} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-3 col-sm-6" label="VALOR PAGO" name="BOL_VALORPAGO" value={boleto.BOL_VALORPAGO} readOnly disabled/>
                            </div>

                            <strong>Banco</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-3" label="BANCO" name="CON_BANCO" value={boleto.CON_BANCO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-9" label="NOME BANCO" name="BAN_NOME" value={boleto.BAN_NOME} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="AGÊNCIA" name="CON_AGENCIA" value={[boleto.CON_AGENCIA, boleto.CON_AGENCIADIGITO].filter(v => v !== null && v !== undefined && v !== '').join('-')} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CONTA" name="CON_CONTA" value={[boleto.CON_CONTA, boleto.CON_CONTADIGITO].filter(v => v !== null && v !== undefined && v !== '').join('-')} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CEDENTE" name="CON_CEDENTE" value={[boleto.CON_CEDENTE, boleto.CON_CEDENTEDIGITO].filter(v => v !== null && v !== undefined && v !== '').join('-')} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CONVÊNIO" name="BOL_CONVENIO" value={boleto.BOL_CONVENIO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-3">
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="CARTEIRA" name="BOL_CARTEIRA" value={boleto.BOL_CARTEIRA} set={setBoleto} length="10" upper readOnly={campos} disabled={campos}/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="CÓD. CARTEIRA" name="BOL_CARTEIRACOD" value={boleto.BOL_CARTEIRACOD} set={setBoleto} keyfilter="int" readOnly={campos} disabled={campos}/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="MODALIDADE" name="BOL_MODALIDADE" value={boleto.BOL_MODALIDADE} set={setBoleto} keyfilter="int" readOnly={campos} disabled={campos}/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="ESPÉCIE" name="BOL_ESPECIE" value={boleto.BOL_ESPECIE} set={setBoleto} length="5" upper readOnly={campos} disabled={campos}/>
                                <PettFieldDrop size="col-lg-4 col-md-6 col-sm-8" label="ESPÉCIE DOC." name="BOL_ESPECIEDOC" value={boleto.BOL_ESPECIEDOC} set={setBoleto} options={selectEspecieDoc} readOnly={campos} disabled={campos}/>
                                <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="ACEITE" name="BOL_ACEITE" value={boleto.BOL_ACEITE} set={setBoleto} options={selectAceite} readOnly={campos} disabled={campos}/>
                            </div>

                            <strong>Multa, juros, protesto e baixa</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="TIPO MULTA" name="BOL_MULTATIPO" value={boleto.BOL_MULTATIPO} set={setBoleto} options={selectMultaTipo} readOnly={campos} disabled={campos}/>
                                <PettFieldFloat size="col-lg-1 col-md-2 col-sm-6" label="% MULTA" name="BOL_MULTA" value={boleto.BOL_MULTA} set={setBoleto} readOnly={campos} disabled={campos}/>
                                <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="TIPO MORA" name="BOL_MORATIPO" value={boleto.BOL_MORATIPO} set={setBoleto} options={selectMoraTipo} readOnly={campos} disabled={campos}/>
                                <PettFieldFloat size="col-lg-1 col-md-2 col-sm-6" label="MORA JUROS" name="BOL_MORAJUROS" value={boleto.BOL_MORAJUROS} set={setBoleto} readOnly={campos} disabled={campos}/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="CÓD. MORA" name="BOL_MORACODIGO" value={boleto.BOL_MORACODIGO} set={setBoleto} length="5" upper readOnly={campos} disabled={campos}/>
                                <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="JUROS APÓS" name="BOL_DTJUROSAPOS" value={boleto.BOL_DTJUROSAPOS} set={setBoleto} readOnly={campos} disabled={campos}/>
                            </div>
                            <div className="row g-1 mb-3">
                                <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="TIPO PROTESTO" name="BOL_PROTESTOTIPO" value={boleto.BOL_PROTESTOTIPO} set={setBoleto} options={selectProtestoTipo} readOnly={campos} disabled={campos}/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="CÓD. PROTESTO" name="BOL_PROTESTOCODIGO" value={boleto.BOL_PROTESTOCODIGO} set={setBoleto} keyfilter="int" readOnly={campos} disabled={campos}/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="DIAS PROTESTO" name="BOL_DIASPROTESTO" value={boleto.BOL_DIASPROTESTO} set={setBoleto} keyfilter="int" readOnly={campos} disabled={campos}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA PROTESTO" name="BOL_DTPROTESTO" value={formatarDataStr(boleto.BOL_DTPROTESTO)} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="CÓD. BAIXA" name="BOL_BAIXACODIGO" value={boleto.BOL_BAIXACODIGO} set={setBoleto} keyfilter="int" readOnly={campos} disabled={campos}/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="DIAS BAIXA" name="BOL_DIASBAIXA" value={boleto.BOL_DIASBAIXA} set={setBoleto} keyfilter="int" readOnly={campos} disabled={campos}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA BAIXA BANCO" name="BOL_DTBAIXABANCO" value={formatarDataStr(boleto.BOL_DTBAIXABANCO)} readOnly disabled/>
                            </div>

                            <strong>Cobrança</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="NOSSO NÚMERO" name="BOL_NOSSONUMERO" value={boleto.BOL_NOSSONUMERO} readOnly disabled/>
                                <PettFieldText size="col-lg-5 col-md-8 col-sm-12" label="LINHA DIGITÁVEL" name="BOL_LINHADIGITAVEL" value={boleto.BOL_LINHADIGITAVEL} readOnly disabled/>
                                <PettFieldText size="col-lg-4 col-md-6 col-sm-12" label="CÓDIGO DE BARRAS" name="BOL_CODIGOBARRAS" value={boleto.BOL_CODIGOBARRAS} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-3">
                                <PettFieldText size="col-lg-8 col-md-12 col-sm-12" label="QRCODE PIX" name="BOL_QRCODEPIX" value={boleto.BOL_QRCODEPIX} readOnly disabled/>
                                <PettFieldText size="col-lg-4 col-md-6 col-sm-12" label="CÓD. SOLICITAÇÃO" name="BOL_CODIGOSOLICITACAO" value={boleto.BOL_CODIGOSOLICITACAO} readOnly disabled/>
                            </div>

                            <strong>Endereço do cliente</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CNPJ" name="BOL_CNPJ" value={boleto.BOL_CNPJ} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CPF" name="BOL_CPF" value={boleto.BOL_CPF} readOnly disabled/>
                                <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="ENDEREÇO" name="BOL_ENDERECO" value={boleto.BOL_ENDERECO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NÚMERO" name="BOL_NUMERO" value={boleto.BOL_NUMERO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="COMPLEMENTO" name="BOL_COMPLEMENTO" value={boleto.BOL_COMPLEMENTO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="BAIRRO" name="BOL_BAIRRO" value={boleto.BOL_BAIRRO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="CIDADE" name="BOL_CIDADE" value={boleto.BOL_CIDADE} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="UF" name="BOL_ESTADO" value={boleto.BOL_ESTADO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-8" label="CEP" name="BOL_CEP" value={boleto.BOL_CEP} readOnly disabled/>
                            </div>
                            <PettIf condicional={operacao!=='visualizar'}>
                                <small className="text-muted">O endereço é copiado do cadastro do cliente ao salvar (quando o cliente muda).</small>
                            </PettIf>
                        </PettTabPanel>

                        <PettTabPanel header={'Itens ('+itens.length+')'} disabled={operacao==='inserir'}>
                            <PettIf condicional={operacao==='visualizar' && aberto}>
                                <div className="d-flex gap-1 mb-2">
                                    <PettButton caption="Incluir Itens" icone="plus" click={() => setShowItens(true)}/>
                                    <PettButton caption="Eliminar Todos" icone="minus" click={excluirTodos} disabled={itens.length===0}/>
                                </div>
                            </PettIf>
                            <PettIf condicional={operacao!=='visualizar'}>
                                <small className="text-muted">Salve o boleto para incluir ou eliminar itens.</small>
                            </PettIf>
                            <PettGrid listagem={itens} emptyMessage="Nenhuma conta a receber neste boleto.">
                                <PettColumn field="BOI_RECEBER" header="Conta Receber" sortable></PettColumn>
                                <PettColumn field="REE_TIPODOCTO" header="Tipo Docto." sortable></PettColumn>
                                <PettColumn field="REE_NUMDOCTO" header="Núm. Docto." sortable></PettColumn>
                                <PettColumn field="REE_PARCELANUM" header="Parcela" body={(rowData) => (rowData.REE_PARCELANUM ?? '')+'/'+(rowData.REE_PARCELAQTDE ?? '')} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="REE_DTEMISSAO" header="Emissão" body={(rowData) => formatarDataStr2(rowData,'REE_DTEMISSAO')} sortable align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="REE_DTVENCIMENTO" header="Vencimento" body={(rowData) => formatarDataStr2(rowData,'REE_DTVENCIMENTO')} sortable align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="REE_VALOR" header="Valor" body={(rowData) => formatarMoeda(rowData,'REE_VALOR')} sortable align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="REE_STATUS" header="Status" sortable align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="REE_DTPAGAMENTO" header="Pagamento" body={(rowData) => formatarDataStr2(rowData,'REE_DTPAGAMENTO')} sortable align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="REE_VALORPAGO" header="Valor Pago" body={(rowData) => formatarMoeda(rowData,'REE_VALORPAGO')} sortable align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="REE_VENDEDOR" header="Vendedor" sortable></PettColumn>
                                <PettColumn header="" body={bodyExcluirItem} align="center"></PettColumn>
                            </PettGrid>
                        </PettTabPanel>

                        <PettTabPanel header="Instruções e Desconto">
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-12" label="INSTRUÇÃO 1" name="BOL_INSTRUCAO1" value={boleto.BOL_INSTRUCAO1} set={setBoleto} length="100" readOnly={campos} disabled={campos}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-12" label="INSTRUÇÃO 2" name="BOL_INSTRUCAO2" value={boleto.BOL_INSTRUCAO2} set={setBoleto} length="100" readOnly={campos} disabled={campos}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-12" label="INSTRUÇÃO 3" name="BOL_INSTRUCAO3" value={boleto.BOL_INSTRUCAO3} set={setBoleto} length="100" readOnly={campos} disabled={campos}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-12" label="INSTRUÇÃO 4" name="BOL_INSTRUCAO4" value={boleto.BOL_INSTRUCAO4} set={setBoleto} length="100" readOnly={campos} disabled={campos}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-12" label="INSTRUÇÃO 5" name="BOL_INSTRUCAO5" value={boleto.BOL_INSTRUCAO5} set={setBoleto} length="100" readOnly={campos} disabled={campos}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-12" label="LOCAL DE PAGAMENTO" name="BOL_LOCALPAGTO" value={boleto.BOL_LOCALPAGTO} set={setBoleto} length="120" readOnly={campos} disabled={campos}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldDrop size="col-lg-4 col-md-6 col-sm-12" label="TIPO DE DESCONTO" name="BOL_DESCTIPO" value={boleto.BOL_DESCTIPO} set={setBoleto} options={selectDescontoBoleto} readOnly={campos} disabled={campos}/>
                                <PettFieldFloat size="col-lg-2 col-md-2 col-sm-4" label="% DESCONTO" name="BOL_DESCPORC" value={boleto.BOL_DESCPORC} set={setBoleto} readOnly={campos} disabled={campos}/>
                                <PettFieldMoney size="col-lg-2 col-md-2 col-sm-4" label="VALOR DESCONTO" name="BOL_DESCVALOR" value={boleto.BOL_DESCVALOR} set={setBoleto} readOnly={campos} disabled={campos}/>
                                <PettFieldDate size="col-lg-2 col-md-2 col-sm-4" label="DATA DESCONTO" name="BOL_DTDESCONTO" value={boleto.BOL_DTDESCONTO} set={setBoleto} readOnly={campos} disabled={campos}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldTextArea size="col-12" label="OBSERVAÇÕES" name="BOL_OBSERVACOES" value={boleto.BOL_OBSERVACOES} set={setBoleto} rows={5} readOnly={campos} disabled={campos}/>
                            </div>
                        </PettTabPanel>
                    </PettTab>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-1 g-1">
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="CÓDIGO" name="BOL_CODIGO" value={pesquisa.BOL_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NOSSO NÚMERO" name="BOL_NOSSONUMERO" value={pesquisa.BOL_NOSSONUMERO} set={setPesquisa}/>
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="CLIENTE" name="BOL_CLIENTE" value={pesquisa.BOL_CLIENTE} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-3 col-md-5 col-sm-8" label="NOME CLIENTE" name="BOL_NOME" value={pesquisa.BOL_NOME} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="STATUS" name="BOL_STATUS" value={pesquisa.BOL_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>
                <div className="row mb-3 g-1">
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="DATA" name="TIPODATA" value={pesquisa.TIPODATA} set={setPesquisa} options={tipoDataPesquisa}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="DE" name="datainicial" value={pesquisa.datainicial} set={setPesquisa}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="ATÉ" name="datafinal" value={pesquisa.datafinal} set={setPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="BOL_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="BOL_STATUS" header="Status" body={bodyStatus} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="BOL_NOSSONUMERO" header="Nosso Número" sortable></PettColumn>
                    <PettColumn field="BOL_CLIENTE" header="Cliente" sortable></PettColumn>
                    <PettColumn field="BOL_NOME" header="Nome" sortable></PettColumn>
                    <PettColumn field="BOL_DTVENCIMENTO" header="Vencimento" body={(rowData) => formatarDataStr2(rowData,'BOL_DTVENCIMENTO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="BOL_DTPAGAMENTO" header="Pagamento" body={(rowData) => formatarDataStr2(rowData,'BOL_DTPAGAMENTO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="BOL_VALORTOTAL" header="Valor Total" body={(rowData) => formatarMoeda(rowData,'BOL_VALORTOTAL')} sortable align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="BOL_VALORPAGO" header="Valor Pago" body={(rowData) => formatarMoeda(rowData,'BOL_VALORPAGO')} sortable align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="CON_NOME" header="Conta" sortable></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />

        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { selecionar(data, setBoleto, mapaClientes); setShowClientesLoc(false); }}/>
        <ContasLoc showModal={showContasLoc} onCloseModal={(data) => { setShowContasLoc(false); if (data.LOC) { setBoleto(prev => ({ ...prev, BOL_CONTA: data.CON_CODIGO })); aplicarConta(data.CON_CODIGO); } }}/>
        <PettIf condicional={showItens}>
            <BoletosItens showModal={showItens} boleto={boleto} onCloseModal={(registro) => { setShowItens(false); if (registro) setBoleto(registro); }}/>
        </PettIf>
        <PettIf condicional={showBaixar}>
            <BoletosBaixar showModal={showBaixar} boleto={boleto} onCloseModal={(registro) => { setShowBaixar(false); if (registro) setBoleto(registro); }}/>
        </PettIf>
        <PettIf condicional={showRelatorios}>
            <BoletosRel showModal={showRelatorios} onCloseModal={() => setShowRelatorios(false)}/>
        </PettIf>
        <PettIf condicional={!!envioWhatsApp}>
            <WhatsAppEnviar showModal={!!envioWhatsApp} titulo={'Enviar o boleto '+boleto.BOL_CODIGO+' por WhatsApp'} cliente={envioWhatsApp?.BOL_CLIENTE}
                mensagem={envioWhatsApp?.MENSAGEM} op="enviarboleto" dados={{ BOL_CODIGO: boleto.BOL_CODIGO, RECIBO: '' }}
                onCloseModal={() => setEnvioWhatsApp(null)}/>
        </PettIf>
        <PettIf condicional={!!envioEmail}>
            <EmailsEnviar showModal={!!envioEmail} inicial={envioEmail?.inicial} anexosFixos={envioEmail?.anexos ?? []}
                onCloseModal={() => setEnvioEmail(null)}/>
        </PettIf>
        <PettIf condicional={showSelecionar}>
            <BoletosSelecionar showModal={showSelecionar} onCloseModal={() => setShowSelecionar(false)}/>
        </PettIf>
    </>
}

export default Boletos;

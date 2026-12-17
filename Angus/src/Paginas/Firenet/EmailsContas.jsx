//Atualizacoes:
//2026.12.02 - Revisada com o FormEmailsContas do Firenet: a senha nao volta do Phill (em branco mantem a atual), padroes do
//             AfterInsert (confirmacao N, timeout 20000, SSL e TLS S), assinatura em HTML (PettEditor), botao Enviar teste
//             (op testar) e imports na ordem do padrao.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettEditor } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldPass } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import { selectAtivoInativo, selectSimNao } from '../../Combox';
import { formatarAtivoInativo, formatarDataStr, formatarDataStr2, tratarCatch } from '../../Funcoes';

const pesquisaVazia = { EMC_CODIGO: '', EMC_NOME: '', EMC_EMAIL: '', EMC_STATUS: '' };
const statusPesquisa = [{ value: '', label: 'TODOS' }, ...selectAtivoInativo];

// padroes do AfterInsert da TBEmailsContas do Firenet (as portas sao as mais comuns).
const vazio = {
    EMC_ASSINATURA: '',
    EMC_CODIGO: '',
    EMC_CONFIRMACAO: 'N',
    EMC_DTCADASTRO: '',
    EMC_EMAIL: '',
    EMC_LOGIN: '',
    EMC_NOME: '',
    EMC_POP: '',
    EMC_POPPORTA: '110',
    EMC_REPLYTO: '',
    EMC_SENHA: '',
    EMC_SMTP: '',
    EMC_SMTPPORTA: '587',
    EMC_SSL: 'S',
    EMC_STATUS: 'A',
    EMC_TIMEOUT: '20000',
    EMC_TLS: 'S',
    SENHA: 'N',
};

// Campos enviados ao salvar. A senha so vai se foi digitada (em branco o Phill mantem a atual).
const transformarDados = (dados) => ({
    EMC_CODIGO: dados.EMC_CODIGO || '',
    EMC_NOME: dados.EMC_NOME || '',
    EMC_EMAIL: dados.EMC_EMAIL || '',
    EMC_REPLYTO: dados.EMC_REPLYTO || '',
    EMC_SMTP: dados.EMC_SMTP || '',
    EMC_SMTPPORTA: dados.EMC_SMTPPORTA ?? '',
    EMC_POP: dados.EMC_POP || '',
    EMC_POPPORTA: dados.EMC_POPPORTA ?? '',
    EMC_LOGIN: dados.EMC_LOGIN || '',
    EMC_SENHA: dados.EMC_SENHA || '',
    EMC_CONFIRMACAO: dados.EMC_CONFIRMACAO || 'N',
    EMC_SSL: dados.EMC_SSL || 'S',
    EMC_TLS: dados.EMC_TLS || 'S',
    EMC_TIMEOUT: dados.EMC_TIMEOUT ?? '',
    EMC_STATUS: dados.EMC_STATUS || 'A',
    EMC_ASSINATURA: dados.EMC_ASSINATURA || '',
});

function EmailsContas() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/emailscontas', 'EmailsContas listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('EmailsContas', pesquisaVazia);
    const [ teste, setTeste ] = useState(null); // { DESTINATARIO } com o modal aberto.
    const [ testando, setTestando ] = useState(false);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: emailsConta,
        salvar,
        setOperacao,
        setRegistro: setEmailsConta,
        visualizar,
    } = useTabela('firenet/emailscontas', vazio, 'EMC_CODIGO', 'EMC_NOME', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(emailsConta, () => listar(pesquisa, true));
    const hEditar    = () => editar(emailsConta);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }

    useEffect(() => {
        listar(carregarPesquisa(), true);
        //eslint-disable-next-line
    },[]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    // EnviarEmailDeTeste1Click do Firenet: o destinatario padrao e o proprio e-mail da conta.
    async function enviarTeste() {
        if (!teste?.DESTINATARIO) { PettMensagem.aviso('Ooops!', 'Digite o email do destinatário.'); return; }
        const formData = new FormData();
        formData.set('op', 'testar');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('EMC_CODIGO', emailsConta.EMC_CODIGO);
        formData.set('DESTINATARIO', teste.DESTINATARIO);
        setTestando(true);
        try {
            const response = await Api.post('firenet/emailscontas', formData);
            if (response.data.erro === 'S') throw response;
            setTeste(null);
            PettMensagem.sucesso('Yessss!', response.data.msg);
        } catch (error) {
            tratarCatch('EmailsContas testar', error, logout);
        }
        setTestando(false);
    }

    const temSenha = emailsConta.SENHA === 'S';

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Contas de E-mail" linkBack="/">
            <PettButton caption="Localizar"    icone="search"      click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"         icone="plus"        click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"      icone="minus"       click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"       icone="pencil"      click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Enviar teste" icone="paper_plane" click={() => setTeste({ DESTINATARIO: emailsConta.EMC_EMAIL ?? '' })} condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"       icone="checkmark"   click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"     icone="cancel"      click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"     icone="cancel"      click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={emailsConta.EMC_USUARIO} data={emailsConta.EMC_DTATUALIZACAO} hora={emailsConta.EMC_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CÓDIGO" name="EMC_CODIGO" value={emailsConta.EMC_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="DATA CADASTRO" name="EMC_DTCADASTRO" value={formatarDataStr(emailsConta.EMC_DTCADASTRO)} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="STATUS" name="EMC_STATUS" value={emailsConta.EMC_STATUS} set={setEmailsConta} options={selectAtivoInativo} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="NOME (REMETENTE)" name="EMC_NOME" value={emailsConta.EMC_NOME} set={setEmailsConta} upper={false} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="E-MAIL" name="EMC_EMAIL" value={emailsConta.EMC_EMAIL} set={setEmailsConta} upper={false} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="RESPONDER PARA" name="EMC_REPLYTO" value={emailsConta.EMC_REPLYTO} set={setEmailsConta} upper={false} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-4 col-md-8 col-sm-8" label="SMTP" name="EMC_SMTP" value={emailsConta.EMC_SMTP} set={setEmailsConta} upper={false} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-4 col-sm-4" label="PORTA SMTP" name="EMC_SMTPPORTA" value={emailsConta.EMC_SMTPPORTA} set={setEmailsConta} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-8 col-sm-8" label="POP3" name="EMC_POP" value={emailsConta.EMC_POP} set={setEmailsConta} upper={false} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-4 col-sm-4" label="PORTA POP3" name="EMC_POPPORTA" value={emailsConta.EMC_POPPORTA} set={setEmailsConta} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-4 col-md-6 col-sm-12" label="LOGIN" name="EMC_LOGIN" value={emailsConta.EMC_LOGIN} set={setEmailsConta} upper={false} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldPass size="col-lg-4 col-md-6 col-sm-12" label={temSenha ? 'SENHA (EM BRANCO MANTÉM A ATUAL)' : 'SENHA'} name="EMC_SENHA" value={emailsConta.EMC_SENHA ?? ''} set={setEmailsConta} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="CONFIRMAÇÃO" name="EMC_CONFIRMACAO" value={emailsConta.EMC_CONFIRMACAO} set={setEmailsConta} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="SSL" name="EMC_SSL" value={emailsConta.EMC_SSL} set={setEmailsConta} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="TLS" name="EMC_TLS" value={emailsConta.EMC_TLS} set={setEmailsConta} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="TIMEOUT (MS)" name="EMC_TIMEOUT" value={emailsConta.EMC_TIMEOUT} set={setEmailsConta} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <PettEditor label="ASSINATURA" name="EMC_ASSINATURA" value={emailsConta.EMC_ASSINATURA ?? ''} set={setEmailsConta} altura={220} readOnly={disableFields} disabled={disableFields}/>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-12" label="CÓDIGO" name="EMC_CODIGO" value={pesquisa.EMC_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="NOME" name="EMC_NOME" value={pesquisa.EMC_NOME} set={setPesquisa} upper={false}/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="E-MAIL" name="EMC_EMAIL" value={pesquisa.EMC_EMAIL} set={setPesquisa} upper={false}/>
                    <PettFieldDrop size="col-lg-2 col-md-2 col-sm-12" label="STATUS" name="EMC_STATUS" value={pesquisa.EMC_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={(event) => visualizar(event.EMC_CODIGO)}>
                    <PettColumn field="EMC_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="EMC_NOME" header="Nome" sortable></PettColumn>
                    <PettColumn field="EMC_EMAIL" header="E-mail" sortable></PettColumn>
                    <PettColumn field="EMC_SMTP" header="SMTP" sortable></PettColumn>
                    <PettColumn field="EMC_STATUS" header="Status" body={(rowData) => formatarAtivoInativo(rowData,'EMC_STATUS')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="EMC_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'EMC_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />

        <PettIf condicional={teste !== null}>
            <PettModal show={teste !== null} title={'Enviar e-mail de teste - ' + (emailsConta.EMC_NOME ?? '')} fechar={false} size="md">
                <div className="row g-1 mb-1">
                    <PettFieldText size="col-12" label="DESTINATÁRIO" name="DESTINATARIO" value={teste?.DESTINATARIO ?? ''} set={setTeste} upper={false} disabled={testando}/>
                </div>
                <div className="small text-muted">Envia uma mensagem fixa de teste com as configurações gravadas desta conta (salve antes, se alterou algo).</div>
                <PettModal.Footer>
                    <div className="w-100 d-flex justify-content-end gap-1">
                        <PettButton caption={testando ? 'Enviando...' : 'Enviar'} icone={testando ? 'loading_white' : 'paper_plane'} animado={testando} click={enviarTeste} disabled={testando}/>
                        <PettButton caption="Fechar" icone="cancel" click={() => setTeste(null)} disabled={testando}/>
                    </div>
                </PettModal.Footer>
            </PettModal>
        </PettIf>
    </>
}

export default EmailsContas;

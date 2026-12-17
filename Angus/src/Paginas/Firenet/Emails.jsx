//Atualizacoes:
//2026.12.02 - Criada a partir do FormEmails e do FormEmailsLoc do Firenet (rota firenet/emails do Phill): historico dos e-mails
//             enviados, visualizacao da mensagem, Novo e Reenviar (EmailsEnviar) e Excluir.
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect, useState } from 'react';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldGroup } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldView } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';

import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';

import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import EmailsEnviar from './EmailsEnviar';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import { formatarDataFb, formatarDataStr, formatarDataStr2, formatarHora } from '../../Funcoes';

const pesquisaVazia = { EMA_CODIGO: '', EMA_CLIENTE: '', CLI_NOME: '', EMA_DESTINATARIOS: '', EMA_ENVIADO: '', datainicial: '', datafinal: '' };

const selectEnviado = [
    { value: '', label: 'TODOS' },
    { value: 'S', label: 'ENVIADOS' },
    { value: 'N', label: 'NÃO ENVIADOS' },
];

const bodyEnviado = (rowData) => rowData.EMA_ENVIADO === 'S'
    ? <PettBadge variant="green">ENVIADO</PettBadge>
    : <PettBadge variant="red">NÃO ENVIADO</PettBadge>;

// texto puro vira HTML simples para a visualizacao.
const escaparHtml = (texto) => String(texto ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/\n/g, '<br/>');

function Emails() {
    const { logout } = useContext(AuthContext);
    const { listagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/emails', 'Emails listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Emails', pesquisaVazia);
    const [ envio, setEnvio ] = useState(null); // { email } com o modal de envio aberto (email vazio = novo).

    const {
        carregandoRegistro,
        excluir,
        operacao,
        registro: email,
        setOperacao,
        visualizar,
    } = useTabela('firenet/emails', {}, 'EMA_CODIGO', 'CLI_NOME');

    const filtros = (p = pesquisa) => ({ ...p, datainicial: formatarDataFb(p.datainicial), datafinal: formatarDataFb(p.datafinal) });
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(filtros(), true); };
    const hExcluir   = () => excluir(email, () => listar(filtros(), true));

    useEffect(() => {
        listar(carregarPesquisa().then(filtros), true);
        //eslint-disable-next-line
    },[]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    function fecharEnvio(registro) {
        setEnvio(null);
        if (registro?.EMA_CODIGO) {
            listar(filtros(), true);
            visualizar(registro.EMA_CODIGO);
        }
    }

    // mensagem + assinatura, como sai no e-mail; numa iframe isolada (o HTML do e-mail nao mexe na pagina).
    const corpo = email.EMA_HTML === 'N'
        ? escaparHtml((email.EMA_MENSAGEM ?? '') + (email.EMA_ASSINATURA ?? ''))
        : (email.EMA_MENSAGEM ?? '') + (email.EMA_ASSINATURA ?? '');
    const anexos = [email.EMA_ANEXO, email.EMA_ANEXO2, email.EMA_ANEXO3].filter(Boolean).join(', ');

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="E-mails" linkBack="/">
            <PettButton caption="Localizar" icone="search"      click={() => setOperacao('listar')}           condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"        click={() => setEnvio({ email: null })}       condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Reenviar"  icone="paper_plane" click={() => setEnvio({ email })}             condicional={operacao==="visualizar"}/>
            <PettButton caption="Excluir"   icone="minus"       click={hExcluir}                              condicional={operacao==="visualizar"}/>
            <AtualizadoPor usuario={email.EMA_USUARIO} data={email.EMA_DTATUALIZACAO} hora={email.EMA_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <PettFieldGroup className="mb-3">
                        <PettFieldView size="col-lg-2 col-6" label="CÓDIGO" value={email.EMA_CODIGO}/>
                        <PettFieldView size="col-lg-2 col-6" label="SITUAÇÃO">{bodyEnviado(email)}</PettFieldView>
                        <PettFieldView size="col-lg-4 col-6" label="CADASTRO" value={`${formatarDataStr(email.EMA_DTCADASTRO)} ${formatarHora(email.EMA_HRCADASTRO)}`}/>
                        <PettFieldView size="col-lg-4 col-6" label="ÚLTIMO ENVIO" value={formatarDataStr(email.EMA_DTULTENVIO)}/>
                        <PettFieldView size="col-lg-6 col-12" label="REMETENTE" value={`${email.EMA_EMAILCONTA ?? ''} - ${email.EMC_NOME ?? ''} <${email.EMC_EMAIL ?? ''}>`}/>
                        <PettFieldView size="col-lg-6 col-12" label="VENDEDOR" value={`${email.EMA_VENDEDOR ?? ''} - ${email.VEN_NOME ?? ''}`}/>
                        <PettFieldView size="col-lg-6 col-12" label="CLIENTE" value={`${email.EMA_CLIENTE ?? ''} - ${email.CLI_NOME ?? ''}`}/>
                        <PettFieldView size="col-lg-6 col-12" label="DESTINATÁRIOS" value={email.EMA_DESTINATARIOS}/>
                        <PettFieldView size="col-lg-6 col-12" label="ASSUNTO" value={`${email.EMA_ASSUNTO ?? ''} - ${email.ASS_DESCRICAO ?? ''}`}/>
                        <PettFieldView size="col-lg-6 col-12" label="CÓPIA OCULTA" value={email.EMA_COPIAOCULTA}/>
                        <PettFieldView size="col-lg-3 col-6" label="CONFIRMAÇÃO DE LEITURA" value={email.EMA_CONFIRMACAO === 'S' ? 'SIM' : 'NÃO'}/>
                        <PettFieldView size="col-lg-3 col-6" label="HTML" value={email.EMA_HTML === 'N' ? 'NÃO' : 'SIM'}/>
                        <PettFieldView size="col-lg-6 col-12" label="ANEXOS" value={anexos}/>
                    </PettFieldGroup>
                    <h6 className="mb-1">Mensagem</h6>
                    <iframe title="Mensagem do e-mail" sandbox="" srcDoc={corpo} style={{ width: '100%', height: '55vh', border: '1px solid var(--pett-color-border, #ccc)', background: '#fff' }}/>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-1 g-1">
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-12" label="CÓDIGO" name="EMA_CODIGO" value={pesquisa.EMA_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-12" label="CLIENTE" name="EMA_CLIENTE" value={pesquisa.EMA_CLIENTE} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="NOME CLIENTE" name="CLI_NOME" value={pesquisa.CLI_NOME} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="DESTINATÁRIO" name="EMA_DESTINATARIOS" value={pesquisa.EMA_DESTINATARIOS} set={setPesquisa} upper={false}/>
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-12" label="SITUAÇÃO" name="EMA_ENVIADO" value={pesquisa.EMA_ENVIADO} set={setPesquisa} options={selectEnviado}/>
                </div>
                <div className="row mb-3 g-1">
                    <PettFieldDate size="col-lg-2 col-md-3 col-6" label="ENVIO DE" name="datainicial" value={pesquisa.datainicial} set={setPesquisa}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-6" label="ENVIO ATÉ" name="datafinal" value={pesquisa.datafinal} set={setPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={(event) => visualizar(event.EMA_CODIGO)}>
                    <PettColumn field="EMA_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="EMA_DTULTENVIO" header="Últ. Envio" body={(rowData) => formatarDataStr2(rowData,'EMA_DTULTENVIO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CLI_NOME" header="Cliente" sortable></PettColumn>
                    <PettColumn field="EMA_DESTINATARIOS" header="Destinatários" sortable></PettColumn>
                    <PettColumn field="ASS_DESCRICAO" header="Assunto" sortable></PettColumn>
                    <PettColumn field="EMC_NOME" header="Remetente" sortable></PettColumn>
                    <PettColumn field="VEN_NOME" header="Vendedor" sortable></PettColumn>
                    <PettColumn field="EMA_ENVIADO" header="Situação" body={bodyEnviado} sortable align="center" alignHeader="center"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, filtros())} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />

        <PettIf condicional={envio !== null}>
            <EmailsEnviar showModal={envio !== null} email={envio?.email} onCloseModal={fecharEnvio}/>
        </PettIf>
    </>
}

export default Emails;

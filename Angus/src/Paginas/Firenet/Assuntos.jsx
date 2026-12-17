//Atualizacoes:
//2026.12.02 - Criada a partir do FormAssuntos do Firenet (rota firenet/assuntos do Phill): modelos de e-mail, com o texto em HTML
//             (PettEditor) ou texto puro, e o relatorio do AssuntosFast.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettEditor } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';

import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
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
import { selectAtivoInativo, selectSimNao } from '../../Combox';
import { formatarAtivoInativo, formatarDataStr, formatarDataStr2 } from '../../Funcoes';

const pesquisaVazia = { ASS_CODIGO: '', ASS_DESCRICAO: '', ASS_STATUS: '' };
const statusPesquisa = [{ value: '', label: 'TODOS' }, ...selectAtivoInativo];

// padroes do AfterInsert da TBAssuntos do Firenet.
const vazio = {
    ASS_CODIGO: '',
    ASS_DTCADASTRO: '',
    ASS_DESCRICAO: '',
    ASS_HTML: 'S',
    ASS_STATUS: 'A',
    ASS_TEXTO: '',
};

const transformarDados = (dados) => ({
    ASS_CODIGO: dados.ASS_CODIGO || '',
    ASS_DESCRICAO: dados.ASS_DESCRICAO || '',
    ASS_HTML: dados.ASS_HTML || 'S',
    ASS_STATUS: dados.ASS_STATUS || 'A',
    ASS_TEXTO: dados.ASS_TEXTO || '',
});

function Assuntos() {
    const { logout } = useContext(AuthContext);
    const { imprimir } = useRelatorio('firenet/assuntos', 'Assuntos imprimir');
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/assuntos', 'Assuntos listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Assuntos', pesquisaVazia);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: assunto,
        salvar,
        setOperacao,
        setRegistro: setAssunto,
        visualizar,
    } = useTabela('firenet/assuntos', vazio, 'ASS_CODIGO', 'ASS_DESCRICAO', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(assunto, () => listar(pesquisa, true));
    const hEditar    = () => editar(assunto);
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

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Assuntos de E-mail" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Imprimir"  icone="print"     click={() => imprimir()} condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={assunto.ASS_USUARIO} data={assunto.ASS_DTATUALIZACAO} hora={assunto.ASS_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CÓDIGO" name="ASS_CODIGO" value={assunto.ASS_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="DATA CADASTRO" name="ASS_DTCADASTRO" value={formatarDataStr(assunto.ASS_DTCADASTRO)} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="STATUS" name="ASS_STATUS" value={assunto.ASS_STATUS} set={setAssunto} options={selectAtivoInativo} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="HTML" name="ASS_HTML" value={assunto.ASS_HTML} set={setAssunto} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-6 col-md-9 col-sm-12" label="DESCRIÇÃO (ASSUNTO DO E-MAIL)" name="ASS_DESCRICAO" value={assunto.ASS_DESCRICAO} set={setAssunto} length="50" upper={false} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <PettIf condicional={assunto.ASS_HTML!=='N'}>
                        <PettEditor label="TEXTO" name="ASS_TEXTO" value={assunto.ASS_TEXTO ?? ''} set={setAssunto} altura={400} readOnly={disableFields} disabled={disableFields}/>
                    </PettIf>
                    <PettIf condicional={assunto.ASS_HTML==='N'}>
                        <div className="row g-1 mb-1">
                            <PettFieldTextArea size="col-12" label="TEXTO" name="ASS_TEXTO" value={assunto.ASS_TEXTO ?? ''} set={setAssunto} rows={14} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettIf>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-12" label="CÓDIGO" name="ASS_CODIGO" value={pesquisa.ASS_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-5 col-md-6 col-sm-12" label="DESCRIÇÃO" name="ASS_DESCRICAO" value={pesquisa.ASS_DESCRICAO} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-2 col-md-4 col-sm-12" label="STATUS" name="ASS_STATUS" value={pesquisa.ASS_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={(event) => visualizar(event.ASS_CODIGO)}>
                    <PettColumn field="ASS_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="ASS_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="ASS_HTML" header="HTML" sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="ASS_STATUS" header="Status" body={(rowData) => formatarAtivoInativo(rowData,'ASS_STATUS')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="ASS_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'ASS_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default Assuntos;

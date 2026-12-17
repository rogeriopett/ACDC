//Atualizacoes:
//2026.11.30 - Criada a partir do FormCst do Firenet (rota firenet/cst do Phill): CSTs da reforma tributaria.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';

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
import { selectSimNao } from '../../Combox';
import { formatarDataStr, formatarDataStr2 } from '../../Funcoes';

// campos S/N da tela, na ordem do FormCst.
const camposSN = [
    ['CST_EXIGETRIBUTACAO', 'EXIGE TRIBUTAÇÃO'], ['CST_TRANSFCREDITO', 'TRANSF. DE CRÉDITO'], ['CST_CREDPRESIBSZFM', 'CRÉD. PRES. ZFM'],
    ['CST_REDALIQUOTA', 'REDUÇÃO ALÍQUOTA'], ['CST_DIFERIMENTO', 'DIFERIMENTO'], ['CST_AJUSTECREDITO', 'AJUSTE CRÉDITO'],
    ['CST_REDBASE', 'REDUÇÃO BASE'], ['CST_MONOFASICA', 'MONOFÁSICA'],
];

const pesquisaVazia = { CST_CODIGO: '', CST_DESCRICAO: '' };

// padroes do AfterInsert da TBCst do Firenet.
const vazio = { CST_CODIGO: '', CST_DESCRICAO: '', CST_DTCADASTRO: '' };
camposSN.forEach(([campo]) => { vazio[campo] = 'N'; });

// Campos enviados ao salvar.
const transformarDados = (dados) => {
    const enviar = { CST_CODIGO: dados.CST_CODIGO || '', CST_DESCRICAO: dados.CST_DESCRICAO || '' };
    camposSN.forEach(([campo]) => { enviar[campo] = dados[campo] || ''; });
    return enviar;
};

function Cst() {
    const { logout } = useContext(AuthContext);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/cst', 'Cst listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Cst', pesquisaVazia);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: cst,
        salvar,
        setOperacao,
        setRegistro: setCst,
        visualizar,
    } = useTabela('firenet/cst', vazio, 'CST_CODIGO', 'CST_DESCRICAO', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(cst, () => listar(pesquisa, true));
    const hEditar    = () => editar(cst);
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
        visualizar(event.CST_CODIGO);
    };

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de CSTs" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={cst.CST_USUARIO} data={cst.CST_DTATUALIZACAO} hora={cst.CST_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1">
                        {/* o codigo e digitado na inclusao e nao muda depois */}
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="CST_CODIGO" value={cst.CST_CODIGO} set={setCst} keyfilter="int" length="15" readOnly={operacao!=="inserir"} disabled={operacao!=="inserir"}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="CST_DTCADASTRO" value={formatarDataStr(cst.CST_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-8 col-md-6 col-sm-12" label="DESCRIÇÃO" name="CST_DESCRICAO" value={cst.CST_DESCRICAO} set={setCst} length="50" readOnly={disableFields} disabled={disableFields}/>
                        {camposSN.map(([campo, rotulo]) => <PettFieldDrop key={campo} size="col-lg-2 col-md-3 col-sm-4" label={rotulo} name={campo} value={cst[campo]} set={setCst} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>)}
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="CÓDIGO" name="CST_CODIGO" value={pesquisa.CST_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO" name="CST_DESCRICAO" value={pesquisa.CST_DESCRICAO} set={setPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="CST_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="CST_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="CST_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'CST_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CST_USUARIO" header="Atualizado Por" sortable></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default Cst;

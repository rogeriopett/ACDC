//Atualizacoes:
//2026.11.30 - Criada a partir do FormClassTrib do Firenet (rota firenet/classtrib do Phill): classificacoes tributarias da reforma.
//2026.11.30 - Botao "Atualizar com a RF" (op atualizarrf): recarrega a tabela pela API da SVRS, como no Firenet.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';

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
import { selectSimNao } from '../../Combox';
import { formatarDataStr, formatarDataStr2, tratarCatch } from '../../Funcoes';

const selectTipoAliquota = [
    { value: '1 - FIXA', label: '1 - FIXA' },
    { value: '2 - PADRAO', label: '2 - PADRÃO' },
    { value: '3 - SEM ALIQUOTA', label: '3 - SEM ALÍQUOTA' },
    { value: '4 - UNIFORME NACIONAL', label: '4 - UNIFORME NACIONAL' },
    { value: '5 - UNIFORME SETORIAL', label: '5 - UNIFORME SETORIAL' },
];

// campos S/N da tela, na ordem do FormClassTrib.
const camposSN = [
    ['CLT_REDBASE', 'RED. BASE'], ['CLT_CREDITOPRESUMIDO', 'CRÉD. PRESUMIDO'], ['CLT_TRIBUTACAOREGULAR', 'TRIB. REGULAR'], ['CLT_ESTORNOCREDITO', 'ESTORNO CRÉDITO'],
    ['CLT_MONOFASICO', 'MONOFÁSICO'], ['CLT_MONORETENCAO', 'MONOF. RETENÇÃO'], ['CLT_MONORETIDO', 'MONOF. RETIDO'], ['CLT_MONODIFERIMENTO', 'MONOF. DIFERIMENTO'],
];
// documentos em que a classificacao pode ser usada ("Aplicável aos documentos").
const camposDocs = [
    ['CLT_DOCBPE', 'BPE'], ['CLT_DOCBPETA', 'BPETA'], ['CLT_DOCBPETM', 'BPETM'], ['CLT_DOCCTE', 'CTE'], ['CLT_DOCCTEOS', 'CTEOS'],
    ['CLT_DOCDERE', 'DERE'], ['CLT_DOCNF3E', 'NF3E'], ['CLT_DOCNFAG', 'NFAG'], ['CLT_DOCNFCE', 'NFCE'], ['CLT_DOCNFCOM', 'NFCOM'],
    ['CLT_DOCNFE', 'NFE'], ['CLT_DOCNFEABI', 'NFEABI'], ['CLT_DOCNFGAS', 'NFGAS'], ['CLT_DOCNFSE', 'NFSE'], ['CLT_DOCNFSEVIA', 'NFSEVIA'],
];

const pesquisaVazia = { CLT_CODIGO: '', CLT_DESCRICAO: '' };

// padroes do AfterInsert da TBClassTrib do Firenet.
const vazio = { CLT_CODIGO: '', CLT_DESCRICAO: '', CLT_DTCADASTRO: '', CLT_ALIQCBSRED: '0', CLT_ALIQIBSRED: '0', CLT_TIPOALIQUOTA: '' };
[...camposSN, ...camposDocs].forEach(([campo]) => { vazio[campo] = 'N'; });

// Campos enviados ao salvar.
const transformarDados = (dados) => {
    const enviar = {
        CLT_CODIGO: dados.CLT_CODIGO || '',
        CLT_DESCRICAO: dados.CLT_DESCRICAO || '',
        CLT_ALIQCBSRED: dados.CLT_ALIQCBSRED || '',
        CLT_ALIQIBSRED: dados.CLT_ALIQIBSRED || '',
        CLT_TIPOALIQUOTA: dados.CLT_TIPOALIQUOTA || '',
    };
    [...camposSN, ...camposDocs].forEach(([campo]) => { enviar[campo] = dados[campo] || ''; });
    return enviar;
};

function ClassTrib() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/classtrib', 'ClassTrib listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('ClassTrib', pesquisaVazia);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: classTrib,
        salvar,
        setOperacao,
        setRegistro: setClassTrib,
        visualizar,
    } = useTabela('firenet/classtrib', vazio, 'CLT_CODIGO', 'CLT_DESCRICAO', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(classTrib, () => listar(pesquisa, true));
    const hEditar    = () => editar(classTrib);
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
        visualizar(event.CLT_CODIGO);
    };

    // "Atualizar ClassTrib com a RF": o Phill apaga a tabela e carrega de novo pela API da SVRS (certificado da empresa).
    async function atualizarRF() {
        const confirmou = await PettMensagem.confirmar('Atualizar com a Receita Federal?','Deseja atualizar a tabela conforme a Receita Federal?');
        if (!confirmou) return;
        const formData = new FormData();
        formData.set('op','atualizarrf');
        formData.set('empresa',empresaSelecionada.value);
        try {
            PettMensagem.carregando('Atualizando classificações tributárias...');
            const response = await Api.post('firenet/classtrib',formData);
            PettMensagem.fechar();
            if (response.data.erro==='S') throw response;
            setOperacao('listar');
            listar(pesquisa, true);
            PettMensagem.sucesso('Yessss!',response.data.msg);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('ClassTrib atualizarrf',error,logout);
        }
    }

    const campoSN = ([campo, rotulo]) => <PettFieldDrop key={campo} size="col-lg-2 col-md-3 col-sm-4" label={rotulo} name={campo} value={classTrib[campo]} set={setClassTrib} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>;

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Classificações Tributárias" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <PettButton caption="Atualizar com a RF" icone="synchronize" click={atualizarRF} condicional={operacao==="visualizar" || operacao==="listar" || operacao===""}/>
            <AtualizadoPor usuario={classTrib.CLT_USUARIO} data={classTrib.CLT_DTATUALIZACAO} hora={classTrib.CLT_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1">
                        {/* o codigo e digitado na inclusao e nao muda depois */}
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="CLT_CODIGO" value={classTrib.CLT_CODIGO} set={setClassTrib} keyfilter="int" length="15" readOnly={operacao!=="inserir"} disabled={operacao!=="inserir"}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="CLT_DTCADASTRO" value={formatarDataStr(classTrib.CLT_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-8 col-md-6 col-sm-12" label="DESCRIÇÃO" name="CLT_DESCRICAO" value={classTrib.CLT_DESCRICAO} set={setClassTrib} length="300" readOnly={disableFields} disabled={disableFields}/>
                        {camposSN.map(campoSN)}
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="% RED. CBS" name="CLT_ALIQCBSRED" value={classTrib.CLT_ALIQCBSRED} set={setClassTrib} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="% RED. IBS" name="CLT_ALIQIBSRED" value={classTrib.CLT_ALIQIBSRED} set={setClassTrib} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-4 col-md-6 col-sm-8" label="TIPO ALÍQUOTA" name="CLT_TIPOALIQUOTA" value={classTrib.CLT_TIPOALIQUOTA} set={setClassTrib} options={selectTipoAliquota} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <h6 className="mt-3 mb-1">Aplicável aos documentos</h6>
                    <div className="row g-1">
                        {camposDocs.map(campoSN)}
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="CÓDIGO" name="CLT_CODIGO" value={pesquisa.CLT_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO" name="CLT_DESCRICAO" value={pesquisa.CLT_DESCRICAO} set={setPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="CLT_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="CLT_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="CLT_TIPOALIQUOTA" header="Tipo Alíquota" sortable></PettColumn>
                    <PettColumn field="CLT_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'CLT_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CLT_USUARIO" header="Atualizado Por" sortable></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default ClassTrib;

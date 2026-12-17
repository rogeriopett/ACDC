//Atualizacoes:
//2026.11.30 - Criada a partir do FormRegrasFiscais do Firenet (rota firenet/regrasfiscais do Phill): regra, classificacoes tributarias (IBS/CBS e IS) e credito presumido.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldGroup } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldView } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';

import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useLocalizar, CLASSTRIB, CREDITOPRES } from '../../Hooks/useLocalizar';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ClassTribLoc from '../../Componentes/Localizadores/ClassTribLoc';
import ColunaCentral from '../../Componentes/ColunaCentral';
import CreditoPresLoc from '../../Componentes/Localizadores/CreditoPresLoc';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import { formatarDataStr, formatarDataStr2 } from '../../Funcoes';

// dados da classificacao tributaria que a tela mostra (como o LocClassTribExit do Firenet); sufixo _IC (IBS/CBS) ou _IS.
const camposClassTrib = ['DESCRICAO', 'TRIBUTACAOREGULAR', 'REDBASE', 'ALIQIBSRED', 'ALIQCBSRED', 'CREDITOPRESUMIDO', 'MONOFASICO', 'MONODIFERIMENTO', 'MONORETENCAO', 'MONORETIDO'];
const mapaClassTrib = (campoCodigo, sufixo) => {
    const mapa = { [campoCodigo]: 'CLT_CODIGO' };
    camposClassTrib.forEach(c => { mapa['CLT_'+c+sufixo] = 'CLT_'+c; });
    return mapa;
};
const mapaClassTribIC = mapaClassTrib('RGF_CLASSTRIBIBSCBS', '_IC');
const mapaClassTribIS = mapaClassTrib('RGF_CLASSTRIBIS', '_IS');
const mapaCreditoPres = { RGF_CREDITOPRES: 'CPR_CODIGO', CPR_DESCRICAO: 'CPR_DESCRICAO', CPR_APROPRIADFE: 'CPR_APROPRIADFE', CPR_APROPRIAEVENTO: 'CPR_APROPRIAEVENTO', CPR_CBS: 'CPR_CBS', CPR_IBS: 'CPR_IBS', CPR_DEDUZTOTAL: 'CPR_DEDUZTOTAL' };

const pesquisaVazia = { RGF_CODIGO: '', RGF_DESCRICAO: '' };

const vazio = {
    RGF_ALIQCBS: '0',
    RGF_ALIQIBSMUN: '0',
    RGF_ALIQIBSUF: '0',
    RGF_ALIQIS: '0',
    RGF_CLASSTRIBIBSCBS: '',
    RGF_CLASSTRIBIS: '',
    RGF_CODIGO: '',
    RGF_CREDITOPRES: '',
    RGF_DESCRICAO: '',
    RGF_DTCADASTRO: '',
};

// Campos enviados ao salvar.
const transformarDados = (dados) => ({
    RGF_ALIQCBS: dados.RGF_ALIQCBS || '',
    RGF_ALIQIBSMUN: dados.RGF_ALIQIBSMUN || '',
    RGF_ALIQIBSUF: dados.RGF_ALIQIBSUF || '',
    RGF_ALIQIS: dados.RGF_ALIQIS || '',
    RGF_CLASSTRIBIBSCBS: dados.RGF_CLASSTRIBIBSCBS || '',
    RGF_CLASSTRIBIS: dados.RGF_CLASSTRIBIS || '',
    RGF_CODIGO: dados.RGF_CODIGO || '',
    RGF_CREDITOPRES: dados.RGF_CREDITOPRES ?? '',
    RGF_DESCRICAO: dados.RGF_DESCRICAO || '',
});

// S/N -> SIM/NÃO; numeros com 2 a 4 casas.
const simNao = (valor) => valor==='S' ? 'SIM' : valor==='N' ? 'NÃO' : valor;
const percentual = (valor) => (valor===null || valor===undefined || valor==='') ? '' : Number(valor).toLocaleString('pt-BR', { minimumFractionDigits: 2, maximumFractionDigits: 4 });

function RegrasFiscais() {
    const { logout } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/regrasfiscais', 'RegrasFiscais listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('RegrasFiscais', pesquisaVazia);
    // o ClassTribLoc serve para as duas classificacoes (IBS/CBS e IS).
    const [ destinoClassTrib, setDestinoClassTrib ] = useState('');
    const [ showCreditoPresLoc, setShowCreditoPresLoc ] = useState(false);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: regra,
        salvar,
        setOperacao,
        setRegistro: setRegra,
        visualizar,
    } = useTabela('firenet/regrasfiscais', vazio, 'RGF_CODIGO', 'RGF_DESCRICAO', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(regra, () => listar(pesquisa, true));
    const hEditar    = () => editar(regra);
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
        visualizar(event.RGF_CODIGO);
    };

    function classTribLocClose(data) {
        selecionar(data, setRegra, destinoClassTrib==='IS' ? mapaClassTribIS : mapaClassTribIC);
        setDestinoClassTrib('');
    }

    function creditoPresLocClose(data) {
        selecionar(data, setRegra, mapaCreditoPres);
        setShowCreditoPresLoc(false);
    }

    // quadro com os dados da classificacao tributaria escolhida (CST IBS/CBS ou CST IS no Firenet).
    const quadroClassTrib = (titulo, sufixo) => <>
        <div className="col-lg-4 col-md-6 col-12">
            <h6 className="mt-3 mb-1">{titulo}</h6>
            <PettFieldGroup>
                <PettFieldView size="col-6" label="TRIBUTAÇÃO REGULAR" value={simNao(regra['CLT_TRIBUTACAOREGULAR'+sufixo])}/>
                <PettFieldView size="col-6" label="REDUÇÃO BASE" value={simNao(regra['CLT_REDBASE'+sufixo])}/>
                <PettFieldView size="col-6" label="ALIQ. IBS RED." value={percentual(regra['CLT_ALIQIBSRED'+sufixo])}/>
                <PettFieldView size="col-6" label="ALIQ. CBS RED." value={percentual(regra['CLT_ALIQCBSRED'+sufixo])}/>
                <PettFieldView size="col-6" label="CRÉD. PRESUMIDO" value={simNao(regra['CLT_CREDITOPRESUMIDO'+sufixo])}/>
                <PettFieldView size="col-6" label="MONOFÁSICO" value={simNao(regra['CLT_MONOFASICO'+sufixo])}/>
                <PettFieldView size="col-6" label="MONO DIFERIMENTO" value={simNao(regra['CLT_MONODIFERIMENTO'+sufixo])}/>
                <PettFieldView size="col-6" label="MONO RETENÇÃO" value={simNao(regra['CLT_MONORETENCAO'+sufixo])}/>
                <PettFieldView size="col-6" label="MONO RETIDO" value={simNao(regra['CLT_MONORETIDO'+sufixo])}/>
            </PettFieldGroup>
        </div>
    </>;

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Regras Fiscais" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={regra.RGF_USUARIO} data={regra.RGF_DTATUALIZACAO} hora={regra.RGF_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="RGF_CODIGO" value={regra.RGF_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="RGF_DTCADASTRO" value={formatarDataStr(regra.RGF_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-8 col-md-6 col-sm-12" label="DESCRIÇÃO" name="RGF_DESCRICAO" value={regra.RGF_DESCRICAO} set={setRegra} readOnly={disableFields} disabled={disableFields} length="50"/>

                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CLASSTRIB IBS/CBS" name="RGF_CLASSTRIBIBSCBS" value={regra.RGF_CLASSTRIBIBSCBS} set={setRegra} onClick={() => setDestinoClassTrib('IC')} onBlur={(e) => localizar(CLASSTRIB, e.target.value, setRegra, mapaClassTribIC)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-10 col-md-9 col-sm-8" label="DESCRIÇÃO CLASSTRIB IBS/CBS" name="CLT_DESCRICAO_IC" value={regra.CLT_DESCRICAO_IC} readOnly disabled/>
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CLASSTRIB IS" name="RGF_CLASSTRIBIS" value={regra.RGF_CLASSTRIBIS} set={setRegra} onClick={() => setDestinoClassTrib('IS')} onBlur={(e) => localizar(CLASSTRIB, e.target.value, setRegra, mapaClassTribIS)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-10 col-md-9 col-sm-8" label="DESCRIÇÃO CLASSTRIB IS" name="CLT_DESCRICAO_IS" value={regra.CLT_DESCRICAO_IS} readOnly disabled/>
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CRÉDITO PRESUMIDO" name="RGF_CREDITOPRES" value={regra.RGF_CREDITOPRES} set={setRegra} onClick={() => setShowCreditoPresLoc(true)} onBlur={(e) => localizar(CREDITOPRES, e.target.value, setRegra, mapaCreditoPres)} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-10 col-md-9 col-sm-8" label="DESCRIÇÃO CRÉDITO PRESUMIDO" name="CPR_DESCRICAO" value={regra.CPR_DESCRICAO} readOnly disabled/>

                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-6" label="ALIQUOTA CBS" name="RGF_ALIQCBS" value={regra.RGF_ALIQCBS} set={setRegra} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-6" label="ALIQUOTA IBS UF" name="RGF_ALIQIBSUF" value={regra.RGF_ALIQIBSUF} set={setRegra} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-6" label="ALIQUOTA IBS MUN" name="RGF_ALIQIBSMUN" value={regra.RGF_ALIQIBSMUN} set={setRegra} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-6" label="ALIQUOTA IS" name="RGF_ALIQIS" value={regra.RGF_ALIQIS} set={setRegra} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                    </div>

                    <div className="row g-3">
                        {quadroClassTrib('CST IBS/CBS', '_IC')}
                        {quadroClassTrib('CST IS', '_IS')}
                        <div className="col-lg-4 col-md-6 col-12">
                            <h6 className="mt-3 mb-1">Crédito Presumido</h6>
                            <PettFieldGroup>
                                <PettFieldView size="col-6" label="APROPRIA DFE" value={simNao(regra.CPR_APROPRIADFE)}/>
                                <PettFieldView size="col-6" label="APROPRIA EVENTO" value={simNao(regra.CPR_APROPRIAEVENTO)}/>
                                <PettFieldView size="col-6" label="CBS" value={simNao(regra.CPR_CBS)}/>
                                <PettFieldView size="col-6" label="IBS" value={simNao(regra.CPR_IBS)}/>
                                <PettFieldView size="col-6" label="DEDUZ TOTAL" value={simNao(regra.CPR_DEDUZTOTAL)}/>
                            </PettFieldGroup>
                        </div>
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="CÓDIGO" name="RGF_CODIGO" value={pesquisa.RGF_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO" name="RGF_DESCRICAO" value={pesquisa.RGF_DESCRICAO} set={setPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="RGF_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="RGF_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="RGF_CLASSTRIBIBSCBS" header="ClassTrib IBS/CBS" sortable></PettColumn>
                    <PettColumn field="RGF_CLASSTRIBIS" header="ClassTrib IS" sortable></PettColumn>
                    <PettColumn field="RGF_CREDITOPRES" header="Créd. Pres." sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="RGF_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'RGF_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="RGF_USUARIO" header="Atualizado Por" sortable></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />

        <PettIf condicional={destinoClassTrib !== ''}>
            <ClassTribLoc showModal={destinoClassTrib !== ''} onCloseModal={classTribLocClose}/>
        </PettIf>
        <PettIf condicional={showCreditoPresLoc}>
            <CreditoPresLoc showModal={showCreditoPresLoc} onCloseModal={creditoPresLocClose}/>
        </PettIf>
    </>
}

export default RegrasFiscais;

//Atualizacoes:
//2026.12.07 - Criado: atualizar campos em todos os itens da venda ou da NF-e (FormVendasAlterarProdutos e FormNfeAlterarProdutos do
//             Firenet, op atualizaritens de firenet/vendas e firenet/nfes), com a opcao de gravar tambem no cadastro dos produtos.
//2026.12.07 - Labels nos campos de valor (o do campo marcado e DESCRIÇÃO nos localizadores); a marcacao de cada linha ficou sem texto.
import { useEffect, useContext, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldCheck } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, CLASSFISCAL, ICMS, IPI, NATUREZAS, PISCOFINS, UNIDADES } from '../../Hooks/useLocalizar';
import ClassFiscalLoc from '../../Componentes/Localizadores/ClassFiscalLoc';
import IcmsLoc from '../../Componentes/Localizadores/IcmsLoc';
import IpiLoc from '../../Componentes/Localizadores/IpiLoc';
import NaturezasLoc from '../../Componentes/Localizadores/NaturezasLoc';
import PisCofinsLoc from '../../Componentes/Localizadores/PisCofinsLoc';
import UnidadesLoc from '../../Componentes/Localizadores/UnidadesLoc';
import { selectSimNao } from '../../Combox';
import { tratarCatch } from '../../Funcoes';

// a mesma lista (e ordem) do CheckListBox1 do Firenet.
const CAMPOS = ['ALIQCBS', 'ALIQCOFINS', 'ALIQIBSMUN', 'ALIQIBSUF', 'ALIQICMS', 'ALIQICMSST', 'ALIQIPI', 'ALIQPIS', 'CEST', 'CFOP',
                'CLASSFISCAL', 'COMPOEBASEICMS', 'CSTCOFINS', 'CSTICMS', 'CSTIPI', 'CSTPIS', 'UNIDADE'];

const vazio = () => {
    const r = { EXCECAO: '', NAT_DESCRICAO: '', CLF_DESCRICAO: '', ICM_DESCRICAO: '', IPI_DESCRICAO: '', PIS_DESCRICAO: '', COF_DESCRICAO: '',
                UNI_DESCRICAO: '', PRODUTOS: false };
    CAMPOS.forEach(c => { r[c] = ''; r['M_' + c] = false; });
    r.COMPOEBASEICMS = 'S';
    return r;
};

const mapaNaturezas   = { CFOP: 'NAT_CODIGO', NAT_DESCRICAO: 'NAT_DESCRICAO' };
const mapaClassFiscal = { CLASSFISCAL: 'CLF_CODIGO', CLF_DESCRICAO: 'CLF_DESCRICAO', EXCECAO: 'CLF_EXCECAO' };
const mapaIcms        = { CSTICMS: 'ICM_CODIGO', ICM_DESCRICAO: 'ICM_DESCRICAO' };
const mapaIpi         = { CSTIPI: 'IPI_CODIGO', IPI_DESCRICAO: 'IPI_DESCRICAO' };
const mapaPis         = { CSTPIS: 'PIS_CODIGO', PIS_DESCRICAO: 'PIS_DESCRICAO' };
const mapaCofins      = { CSTCOFINS: 'PIS_CODIGO', COF_DESCRICAO: 'PIS_DESCRICAO' };
const mapaUnidades    = { UNIDADE: 'UNI_CODIGO', UNI_DESCRICAO: 'UNI_DESCRICAO' };

// props:
//  showModal, onCloseModal(dados): dados = registro atualizado (capa com ITENS) devolvido pelo Phill, ou null ao cancelar
//  endpoint: 'firenet/vendas' ou 'firenet/nfes'
//  chave: { VED_CODIGO } ou { NFE_CODIGO }
//  itens: itens da tela (so para conferir) e prefixo: 'VEI_' ou 'NFI_'
function AtualizarItens(props) {
    const { showModal, onCloseModal, endpoint, chave, itens = [], prefixo } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const [ campos, setCampos ] = useState(vazio);
    const [ gravando, setGravando ] = useState(false);
    const [ loc, setLoc ] = useState('');   // localizador aberto

    useEffect(() => {
        if (showModal) setCampos(vazio());
    }, [showModal]);

    async function atualizar() {
        const marcados = CAMPOS.filter(c => campos['M_' + c]);
        if (marcados.length === 0) { PettMensagem.aviso('Ooops!', 'Você deve selecionar os campos que quer atualizar.'); return; }
        if (marcados.some(c => String(campos[c] ?? '').trim() === '')) {
            PettMensagem.aviso('Ooops!', 'Você selecionou campos mas não informou um valor para eles. Confira os campos informados.');
            return;
        }
        const confirmou = await PettMensagem.confirmar('Atualizar os itens?', 'Confirma a atualização dos campos informados em todos os itens'
            + (campos.PRODUTOS ? ' e no cadastro dos produtos?' : '?'));
        if (!confirmou) return;

        setGravando(true);
        PettMensagem.carregando('Processando...', 'Atualizando os itens...');
        try {
            const formData = new FormData();
            formData.set('op', 'atualizaritens');
            formData.set('empresa', empresaSelecionada.value);
            for (const c in chave) formData.set(c, chave[c] ?? '');
            formData.set('CAMPOS', marcados.join(','));
            marcados.forEach(c => formData.set(c, campos[c]));
            formData.set('EXCECAO', campos.EXCECAO || '0');
            formData.set('PRODUTOS', campos.PRODUTOS ? 'S' : 'N');
            const response = await Api.post(endpoint, formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            PettMensagem.sucesso('Yessss!', 'Alterações efetuadas.');
            onCloseModal(response.data.msg);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('AtualizarItens', error, logout);
        }
        setGravando(false);
    }

    // uma linha: a marcacao do campo e, ao lado, o valor (habilitado so com o campo marcado).
    const linha = (c, rotulo, campo) => (
        <div className="col-lg-6 col-12" key={c}>
            <div className="row g-1 align-items-end">
                <PettFieldCheck size="col-auto" name={'M_' + c} value={!!campos['M_' + c]} set={setCampos} disabled={gravando}/>
                <div className="col"><div className="row g-1">{campo(!campos['M_' + c] || gravando, rotulo.toUpperCase())}</div></div>
            </div>
        </div>
    );

    const aliquota = (c) => (off, rotulo) => <PettFieldFloat size="col-12" label={rotulo + ' (%)'} name={c} value={campos[c]} set={setCampos} minDigits={2} maxDigits={4} readOnly={off} disabled={off}/>;
    const comLoc = (c, descricao, tabela, mapa, abrir, extras = {}) => (off, rotulo) => <>
        <PettFieldLoc size="col-4" label={rotulo} name={c} value={campos[c]} set={setCampos} onClick={() => setLoc(abrir)}
            onBlur={(e) => localizar(tabela, e.target.value, setCampos, mapa)} readOnly={off} disabled={off} {...extras}/>
        <PettFieldText size="col-8" label="DESCRIÇÃO" name={descricao} value={campos[descricao]} readOnly disabled/>
    </>;

    const p = prefixo;
    return <>
        <PettModal show={showModal} title="Atualizar campos nos itens" fechar={false} size="xl">
            <PettGrid listagem={itens}>
                <PettColumn field={p + 'SEQUENCIA'} header="Item" align="right" alignHeader="right"></PettColumn>
                <PettColumn field={p + 'PRODUTO'} header="Código" align="right" alignHeader="right"></PettColumn>
                <PettColumn field={p + 'DESCRICAO'} header="Produto"></PettColumn>
                <PettColumn field={p + 'UNIDADE'} header="Un."></PettColumn>
                <PettColumn field={p + 'CFOP'} header="CFOP"></PettColumn>
                <PettColumn field={p + 'CLASSFISCAL'} header="Class. Fiscal"></PettColumn>
                <PettColumn field={p + 'CSTICMS'} header="CST ICMS"></PettColumn>
                <PettColumn field={p + 'ALIQICMS'} header="%ICMS" align="right" alignHeader="right"></PettColumn>
                <PettColumn field={p + 'ALIQIPI'} header="%IPI" align="right" alignHeader="right"></PettColumn>
                <PettColumn field={p + 'ALIQCBS'} header="%CBS" align="right" alignHeader="right"></PettColumn>
                <PettColumn field={p + 'ALIQIBSUF'} header="%IBS UF" align="right" alignHeader="right"></PettColumn>
                <PettColumn field={p + 'ALIQIBSMUN'} header="%IBS Mun." align="right" alignHeader="right"></PettColumn>
            </PettGrid>

            <div className="small mt-3 mb-2">Selecione os campos desejados e informe os valores. Eles serão gravados em todos os itens.</div>
            <div className="row g-2 mb-1">
                {linha('ALIQCBS', 'Aliq. CBS', aliquota('ALIQCBS'))}
                {linha('ALIQCOFINS', 'Aliq. COFINS', aliquota('ALIQCOFINS'))}
                {linha('ALIQIBSMUN', 'Aliq. IBS Mun.', aliquota('ALIQIBSMUN'))}
                {linha('ALIQIBSUF', 'Aliq. IBS UF', aliquota('ALIQIBSUF'))}
                {linha('ALIQICMS', 'Aliq. ICMS', aliquota('ALIQICMS'))}
                {linha('ALIQICMSST', 'Aliq. ICMS ST', aliquota('ALIQICMSST'))}
                {linha('ALIQIPI', 'Aliq. IPI', aliquota('ALIQIPI'))}
                {linha('ALIQPIS', 'Aliq. PIS', aliquota('ALIQPIS'))}
                {linha('CEST', 'CEST', (off, rotulo) => <PettFieldText size="col-12" label={rotulo} name="CEST" value={campos.CEST} set={setCampos} keyfilter="int" length="7" readOnly={off} disabled={off}/>)}
                {linha('CFOP', 'CFOP', comLoc('CFOP', 'NAT_DESCRICAO', NATUREZAS, mapaNaturezas, 'naturezas'))}
                {linha('CLASSFISCAL', 'Class. Fiscal', comLoc('CLASSFISCAL', 'CLF_DESCRICAO', CLASSFISCAL, mapaClassFiscal, 'classfiscal', { mask: '99999999' }))}
                {linha('COMPOEBASEICMS', 'Compõe BC', (off, rotulo) => <PettFieldDrop size="col-12" label={rotulo} name="COMPOEBASEICMS" value={campos.COMPOEBASEICMS} set={setCampos} options={selectSimNao} readOnly={off} disabled={off}/>)}
                {linha('CSTCOFINS', 'CST COFINS', comLoc('CSTCOFINS', 'COF_DESCRICAO', PISCOFINS, mapaCofins, 'cofins'))}
                {linha('CSTICMS', 'CST ICMS', comLoc('CSTICMS', 'ICM_DESCRICAO', ICMS, mapaIcms, 'icms'))}
                {linha('CSTIPI', 'CST IPI', comLoc('CSTIPI', 'IPI_DESCRICAO', IPI, mapaIpi, 'ipi'))}
                {linha('CSTPIS', 'CST PIS', comLoc('CSTPIS', 'PIS_DESCRICAO', PISCOFINS, mapaPis, 'pis'))}
                {linha('UNIDADE', 'Unidade', comLoc('UNIDADE', 'UNI_DESCRICAO', UNIDADES, mapaUnidades, 'unidades'))}
            </div>
            <div className="row g-1 mt-2">
                <PettFieldCheck size="col-12" label="Atualizar no cadastro de produtos também (menos CBS e IBS)." name="PRODUTOS" value={!!campos.PRODUTOS} set={setCampos} disabled={gravando}/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Atualizar" icone="checkmark" click={atualizar} disabled={gravando}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal(null)} disabled={gravando}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <NaturezasLoc showModal={loc==='naturezas'} onCloseModal={(data) => { selecionar(data, setCampos, mapaNaturezas); setLoc(''); }}/>
        <ClassFiscalLoc showModal={loc==='classfiscal'} onCloseModal={(data) => { selecionar(data, setCampos, mapaClassFiscal); setLoc(''); }}/>
        <IcmsLoc showModal={loc==='icms'} onCloseModal={(data) => { selecionar(data, setCampos, mapaIcms); setLoc(''); }}/>
        <IpiLoc showModal={loc==='ipi'} onCloseModal={(data) => { selecionar(data, setCampos, mapaIpi); setLoc(''); }}/>
        <PisCofinsLoc showModal={loc==='pis'} onCloseModal={(data) => { selecionar(data, setCampos, mapaPis); setLoc(''); }}/>
        <PisCofinsLoc showModal={loc==='cofins'} onCloseModal={(data) => { selecionar(data, setCampos, mapaCofins); setLoc(''); }}/>
        <UnidadesLoc showModal={loc==='unidades'} onCloseModal={(data) => { selecionar(data, setCampos, mapaUnidades); setLoc(''); }}/>
    </>
}

export default AtualizarItens;

//Atualizacoes:
//2026.12.11 - Criado: item da NFS-e (FormNfseItens do Firenet; ops visualizarItem, inserirItem, atualizarItem e excluirItem de
//             firenet/nfses). Produto (op produto: aliquota do ISS, NBS e tipo de servico do produto), servico (IssLoc), NBS (op nbs),
//             cidade e pais da prestacao, valores e as abas Discriminacao, IBS/CBS (com "Aplicar regra fiscal", op regrafiscal) e IS.
//             Os calculos (total, ISS, tributos, IS e IBS/CBS) sao do Phill (CalcularTotaisNFSeItens).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettTab } from 'pett-componentes';
import { PettTabPanel } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, CIDADES, ISS, PAISES } from '../../Hooks/useLocalizar';
import { useTabela } from '../../Hooks/useTabela';
import CidadesLoc from '../../Componentes/Localizadores/CidadesLoc';
import IssLoc from '../../Componentes/Localizadores/IssLoc';
import PaisesLoc from '../../Componentes/Localizadores/PaisesLoc';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import RegrasFiscaisLoc from '../../Componentes/Localizadores/RegrasFiscaisLoc';
import { selectSimNao } from '../../Combox';
import { tratarCatch } from '../../Funcoes';
import './ItensModal.css';

const mapaCidades = { NSI_CIDADECODIGO: 'CID_CODIGO', NSI_CIDADE: 'CID_NOME' };
const mapaIss     = { NSI_SERVICO: 'ISS_CODIGO', ISS_DESCRICAO: 'ISS_DESCRICAO', NSI_ALIQUOTA: 'ISS_ALIQUOTAMUNICIPAL' };
const mapaPaises  = { NSI_PAIS: 'PAI_CODIGO' };

const vazio = {
    NSI_CODIGO: '',
    NSI_PRODUTO: '',
    PRO_NOME: '',
    NSI_DESCRICAO: '',
    NSI_SERVICO: '',
    ISS_DESCRICAO: '',
    NSI_NBS: '',
    NBS_DESCRICAO: '',
    NSI_CIDADECODIGO: '',
    NSI_CIDADE: '',
    NSI_PAIS: 1058,
    NSI_PRESTADONOPAIS: 'S',
    NSI_ALIQUOTA: 0,
    NSI_QUANTIDADE: 1,   // numero: texto o PettFieldFloat le como digitos (com 3 casas, '1' vira 0,001)
    NSI_VALORUNIT: 0,
    NSI_VALORDEDUCOES: 0,
    NSI_VALORDESCCOND: 0,
    NSI_VALORDESCINCOND: 0,
    NSI_BASEISS: 0,
    NSI_VALORISS: 0,
    NSI_VALORTOTAL: 0,
    NSI_VALORTRIBUTOS: 0,
    NSI_ALIQIBSMUN: 0,
    NSI_ALIQIBSMUNDIF: 0,
    NSI_ALIQIBSMUNRED: 0,
    NSI_ALIQIBSMUNEFE: 0,
    NSI_ALIQIBSUF: 0,
    NSI_ALIQIBSUFDIF: 0,
    NSI_ALIQIBSUFRED: 0,
    NSI_ALIQIBSUFEFE: 0,
    NSI_ALIQCBS: 0,
    NSI_ALIQCBSDIF: 0,
    NSI_ALIQCBSRED: 0,
    NSI_ALIQCBSEFE: 0,
    NSI_BASEIBSCBS: 0,
    NSI_VALORIBSMUN: 0,
    NSI_VALORIBSMUNDIF: 0,
    NSI_VALORIBSMUNDEV: 0,
    NSI_VALORIBSUF: 0,
    NSI_VALORIBSUFDIF: 0,
    NSI_VALORIBSUFDEV: 0,
    NSI_VALORIBS: 0,
    NSI_VALORCBS: 0,
    NSI_VALORCBSDIF: 0,
    NSI_VALORCBSDEV: 0,
    NSI_CLASSTRIBIBSCBS: '',
    NSI_CSTIBSCBS: '',
    NSI_ALIQIBSCREDPRES: 0,
    NSI_IBSCREDITOPRES: 0,
    NSI_VALORIBSCREDPRES: 0,
    NSI_VALORIBSCREDPRESSUS: 0,
    NSI_ALIQCBSCREDPRES: 0,
    NSI_CBSCREDITOPRES: 0,
    NSI_VALORCBSCREDPRES: 0,
    NSI_VALORCBSCREDPRESSUS: 0,
    NSI_CLASSTRIBIS: '',
    NSI_CSTIS: '',
    NSI_ALIQIS: 0,
    NSI_ALIQISESP: 0,
    NSI_BASEIS: 0,
    NSI_VALORIS: 0,
};

// props: showModal, onCloseModal(nfse | {}), nfse (a capa: NFS_CODIGO), item ({ NSI_CODIGO } ou o item da grade), aberta (NFS-e em
// aberto e sem protocolo: so assim o item pode ser alterado) e parametros (op parametros: padroes do item novo, como o
// TBNfseItensAfterInsert do Firenet).
function NfsesItens(props) {
    const { nfse, item, showModal, onCloseModal, aberta, parametros } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();

    // o item que vem do Phill nao tem o NFS_CODIGO (so o NSI_NFSE): vai sempre o da capa.
    const transformarDados = (dados) => ({ ...dados, NFS_CODIGO: nfse.NFS_CODIGO });

    const {
        disableFields,
        editar,
        excluir,
        inserir,
        registro,
        salvar,
        setRegistro,
        visualizar,
    } = useTabela('firenet/nfses', vazio, ['NFS_CODIGO', 'NSI_CODIGO'], 'NSI_DESCRICAO', transformarDados, null, {
        ops: { visualizar: 'visualizarItem', inserir: 'inserirItem', atualizar: 'atualizarItem', excluir: 'excluirItem' },
        aoSalvar: onCloseModal, //devolve a NFS-e atualizada para a tela.
    });

    const [ showCidadesLoc, setShowCidadesLoc ] = useState(false);
    const [ showIssLoc, setShowIssLoc ] = useState(false);
    const [ showPaisesLoc, setShowPaisesLoc ] = useState(false);
    const [ showProdutosLoc, setShowProdutosLoc ] = useState(false);
    const [ showRegrasFiscaisLoc, setShowRegrasFiscaisLoc ] = useState(false);

    // Ao abrir o modal: item existente e carregado (editavel so com a nota em aberto), item novo recebe os padroes.
    useEffect(() => {
        if (!showModal) return;
        if (String(item?.NSI_CODIGO ?? '') !== '') {
            const chave = { NFS_CODIGO: nfse.NFS_CODIGO, NSI_CODIGO: item.NSI_CODIGO };
            aberta ? editar(chave) : visualizar(chave);
        } else {
            const p = parametros ?? {};
            inserir({
                NFS_CODIGO: nfse.NFS_CODIGO,
                NSI_SERVICO: p.PAR_NFSESERVICO ?? '',
                ISS_DESCRICAO: p.ISS_DESCRICAO ?? '',
                NSI_ALIQUOTA: Number(p.ISS_ALIQUOTAMUNICIPAL ?? 0),
                NSI_CIDADECODIGO: p.EMP_CIDADECODIGO ?? '',
                NSI_CIDADE: p.EMP_CIDADE ?? '',
            });
        }
        //eslint-disable-next-line
    },[item, showModal]);

    async function chamar(op, campos) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('NFS_CODIGO', nfse.NFS_CODIGO);
        for (const campo in campos) formData.set(campo, campos[campo] ?? '');
        const response = await Api.post('firenet/nfses', formData);
        if (response.data.erro === 'S') throw response;
        return response.data.msg;
    }

    // DBEdit2Exit/PngSpeedButton1Click do FormNfseItens: produto com a aliquota do ISS, o NBS e o tipo de servico dele; a
    // discriminacao recebe o nome do produto se estiver vazia.
    async function aplicarProduto(codigo) {
        if (!codigo) {
            setRegistro(prev => ({ ...prev, NSI_PRODUTO: '', PRO_NOME: '' }));
            return;
        }
        try {
            const dados = await chamar('produto', { PRO_CODIGO: codigo });
            setRegistro(prev => ({
                ...prev,
                ...dados,
                NSI_DESCRICAO: String(prev.NSI_DESCRICAO ?? '').trim() ? prev.NSI_DESCRICAO : dados.PRO_NOME,
            }));
        } catch (error) {
            setRegistro(prev => ({ ...prev, NSI_PRODUTO: '', PRO_NOME: '' }));
            tratarCatch('NfsesItens produto', error, logout);
        }
    }

    function produtosLocClose(data) {
        setShowProdutosLoc(false);
        if (data.LOC === true) aplicarProduto(data.PRO_CODIGO);
    }

    // LocNbsExit do Firenet: descricao do NBS.
    async function nbsBlur(e) {
        const codigo = String(e.target.value ?? '').trim();
        if (!codigo) { setRegistro(prev => ({ ...prev, NBS_DESCRICAO: '' })); return; }
        try {
            const dados = await chamar('nbs', { NBS_CODIGO: codigo });
            setRegistro(prev => ({ ...prev, NSI_NBS: dados.NBS_CODIGO, NBS_DESCRICAO: dados.NBS_DESCRICAO }));
        } catch (error) {
            setRegistro(prev => ({ ...prev, NBS_DESCRICAO: '' }));
            tratarCatch('NfsesItens nbs', error, logout);
        }
    }

    // "Aplicar regra fiscal" (PngBitBtn1Click do FormNfseItens): CBS, reducoes, classificacoes e CSTs da regra escolhida.
    async function regrasFiscaisLocClose(data) {
        setShowRegrasFiscaisLoc(false);
        if (data.LOC !== true) return;
        try {
            const dados = await chamar('regrafiscal', { RGF_CODIGO: data.RGF_CODIGO });
            setRegistro(prev => ({ ...prev, ...dados }));
        } catch (error) {
            tratarCatch('NfsesItens regrafiscal', error, logout);
        }
    }

    const hExcluir  = () => excluir({ ...registro, NFS_CODIGO: nfse.NFS_CODIGO }, onCloseModal);
    const hCancelar = () => onCloseModal({});
    const desabilitado = disableFields || !aberta;

    const titulo = String(registro?.NSI_CODIGO ?? '') !== ''
        ? 'Item ' + registro.NSI_CODIGO + ' da NFS-e ' + nfse.NFS_CODIGO
        : 'Incluir item na NFS-e ' + nfse.NFS_CODIGO;

    return <>
        <PettModal show={showModal} title={titulo} size="xl" fechar={false}>
            <div className="row g-2 mb-3">
                <div className="col-lg-8 col-12 d-flex flex-column gap-2">
                    <div className="item-bloco">
                        <div className="item-secao">Serviço</div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-md-3 col-4" label="PRODUTO" name="NSI_PRODUTO" value={registro.NSI_PRODUTO} set={setRegistro} keyfilter="int"
                                onClick={() => setShowProdutosLoc(true)} onBlur={(e) => aplicarProduto(e.target.value)} readOnly={desabilitado} disabled={desabilitado}/>
                            <PettFieldText size="col-md-9 col-8" label="NOME PRODUTO" name="PRO_NOME" value={registro.PRO_NOME} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-md-3 col-4" label="SERVIÇO (LC 116)" name="NSI_SERVICO" value={registro.NSI_SERVICO} set={setRegistro}
                                onClick={() => setShowIssLoc(true)} onBlur={(e) => localizar(ISS, e.target.value, setRegistro, mapaIss)} readOnly={desabilitado} disabled={desabilitado}/>
                            <PettFieldText size="col-md-9 col-8" label="DESCRIÇÃO SERVIÇO" name="ISS_DESCRICAO" value={registro.ISS_DESCRICAO} readOnly disabled/>
                        </div>
                        <div className="row g-1">
                            <PettFieldText size="col-md-3 col-4" label="NBS" name="NSI_NBS" value={registro.NSI_NBS} set={setRegistro} onBlur={nbsBlur} readOnly={desabilitado} disabled={desabilitado}/>
                            <PettFieldText size="col-md-9 col-8" label="DESCRIÇÃO NBS" name="NBS_DESCRICAO" value={registro.NBS_DESCRICAO} readOnly disabled/>
                        </div>
                    </div>

                    <div className="item-bloco">
                        <div className="item-secao">Local da prestação</div>
                        <div className="row g-1">
                            <PettFieldLoc size="col-md-3 col-4" label="CIDADE" name="NSI_CIDADECODIGO" value={registro.NSI_CIDADECODIGO} set={setRegistro} keyfilter="int"
                                onClick={() => setShowCidadesLoc(true)} onBlur={(e) => localizar(CIDADES, e.target.value, setRegistro, mapaCidades)} readOnly={desabilitado} disabled={desabilitado}/>
                            <PettFieldText size="col-md-5 col-8" label="NOME CIDADE" name="NSI_CIDADE" value={registro.NSI_CIDADE} readOnly disabled/>
                            <PettFieldLoc size="col-md-2 col-6" label="PAÍS" name="NSI_PAIS" value={registro.NSI_PAIS} set={setRegistro} keyfilter="int"
                                onClick={() => setShowPaisesLoc(true)} onBlur={(e) => localizar(PAISES, e.target.value, setRegistro, mapaPaises)} readOnly={desabilitado} disabled={desabilitado}/>
                            <PettFieldDrop size="col-md-2 col-6" label="PRESTADO NO PAÍS" name="NSI_PRESTADONOPAIS" value={registro.NSI_PRESTADONOPAIS} set={setRegistro} options={selectSimNao} readOnly={desabilitado} disabled={desabilitado}/>
                        </div>
                    </div>
                </div>

                <div className="col-lg-4 col-12">
                    <div className="item-bloco h-100">
                        <div className="item-secao">Quantidade e valores</div>
                        <div className="row g-1 mb-1">
                            <PettFieldFloat size="col-6" label="QUANTIDADE" name="NSI_QUANTIDADE" value={registro.NSI_QUANTIDADE} set={setRegistro} minDigits={3} maxDigits={3} readOnly={desabilitado} disabled={desabilitado}/>
                            <PettFieldMoney size="col-6" label="VALOR UNITÁRIO" name="NSI_VALORUNIT" value={registro.NSI_VALORUNIT} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldMoney size="col-6" label="VALOR DEDUÇÕES" name="NSI_VALORDEDUCOES" value={registro.NSI_VALORDEDUCOES} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                            <PettFieldFloat size="col-6" label="% ALÍQUOTA ISS" name="NSI_ALIQUOTA" value={registro.NSI_ALIQUOTA} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldMoney size="col-6" label="DESC. CONDICIONADO" name="NSI_VALORDESCCOND" value={registro.NSI_VALORDESCCOND} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                            <PettFieldMoney size="col-6" label="DESC. INCONDICIONADO" name="NSI_VALORDESCINCOND" value={registro.NSI_VALORDESCINCOND} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldMoney size="col-6" label="BASE CÁLCULO ISS" name="NSI_BASEISS" value={registro.NSI_BASEISS} readOnly disabled/>
                            <PettFieldMoney size="col-6" label="VALOR ISS" name="NSI_VALORISS" value={registro.NSI_VALORISS} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldMoney size="col-12" label="VALOR TRIBUTOS (APROX.)" name="NSI_VALORTRIBUTOS" value={registro.NSI_VALORTRIBUTOS} readOnly disabled/>
                        </div>
                        <div className="row g-1 item-total">
                            <PettFieldMoney size="col-12" label="VALOR TOTAL DO ITEM" name="NSI_VALORTOTAL" value={registro.NSI_VALORTOTAL} inputClass="fw-bold" readOnly disabled/>
                        </div>
                    </div>
                </div>
            </div>

            <PettTab>
                <PettTabPanel header="Discriminação">
                    <div className="row g-1">
                        <PettFieldTextArea size="col-12" label="DISCRIMINAÇÃO DO SERVIÇO" name="NSI_DESCRICAO" value={registro.NSI_DESCRICAO} set={setRegistro} rows={6} readOnly={desabilitado} disabled={desabilitado}/>
                    </div>
                </PettTabPanel>
                <PettTabPanel header="IBS/CBS">
                    <PettIf condicional={!desabilitado}>
                        <div className="mb-2">
                            <PettButton caption="Aplicar regra fiscal" icone="search" click={() => setShowRegrasFiscaisLoc(true)}/>
                        </div>
                    </PettIf>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CST IBS/CBS" name="NSI_CSTIBSCBS" value={registro.NSI_CSTIBSCBS} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CLASS. TRIBUTÁRIA" name="NSI_CLASSTRIBIBSCBS" value={registro.NSI_CLASSTRIBIBSCBS} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE IBS/CBS" name="NSI_BASEIBSCBS" value={registro.NSI_BASEIBSCBS} readOnly disabled/>
                    </div>
                    <strong>IBS municipal</strong>
                    <div className="row g-1 mb-1 pt-1">
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ." name="NSI_ALIQIBSMUN" value={registro.NSI_ALIQIBSMUN} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="% DIFERIMENTO" name="NSI_ALIQIBSMUNDIF" value={registro.NSI_ALIQIBSMUNDIF} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="% REDUÇÃO" name="NSI_ALIQIBSMUNRED" value={registro.NSI_ALIQIBSMUNRED} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. EFETIVA" name="NSI_ALIQIBSMUNEFE" value={registro.NSI_ALIQIBSMUNEFE} minDigits={2} maxDigits={4} readOnly disabled/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DEVOLUÇÃO" name="NSI_VALORIBSMUNDEV" value={registro.NSI_VALORIBSMUNDEV} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DIFERIMENTO" name="NSI_VALORIBSMUNDIF" value={registro.NSI_VALORIBSMUNDIF} readOnly disabled/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS MUN." name="NSI_VALORIBSMUN" value={registro.NSI_VALORIBSMUN} readOnly disabled/>
                    </div>
                    <strong>IBS estadual</strong>
                    <div className="row g-1 mb-1 pt-1">
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ." name="NSI_ALIQIBSUF" value={registro.NSI_ALIQIBSUF} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="% DIFERIMENTO" name="NSI_ALIQIBSUFDIF" value={registro.NSI_ALIQIBSUFDIF} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="% REDUÇÃO" name="NSI_ALIQIBSUFRED" value={registro.NSI_ALIQIBSUFRED} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. EFETIVA" name="NSI_ALIQIBSUFEFE" value={registro.NSI_ALIQIBSUFEFE} minDigits={2} maxDigits={4} readOnly disabled/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DEVOLUÇÃO" name="NSI_VALORIBSUFDEV" value={registro.NSI_VALORIBSUFDEV} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DIFERIMENTO" name="NSI_VALORIBSUFDIF" value={registro.NSI_VALORIBSUFDIF} readOnly disabled/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS UF" name="NSI_VALORIBSUF" value={registro.NSI_VALORIBSUF} readOnly disabled/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR TOTAL IBS" name="NSI_VALORIBS" value={registro.NSI_VALORIBS} readOnly disabled/>
                    </div>
                    <strong>CBS</strong>
                    <div className="row g-1 mb-1 pt-1">
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ." name="NSI_ALIQCBS" value={registro.NSI_ALIQCBS} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="% DIFERIMENTO" name="NSI_ALIQCBSDIF" value={registro.NSI_ALIQCBSDIF} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="% REDUÇÃO" name="NSI_ALIQCBSRED" value={registro.NSI_ALIQCBSRED} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. EFETIVA" name="NSI_ALIQCBSEFE" value={registro.NSI_ALIQCBSEFE} minDigits={2} maxDigits={4} readOnly disabled/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DEVOLUÇÃO" name="NSI_VALORCBSDEV" value={registro.NSI_VALORCBSDEV} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DIFERIMENTO" name="NSI_VALORCBSDIF" value={registro.NSI_VALORCBSDIF} readOnly disabled/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS" name="NSI_VALORCBS" value={registro.NSI_VALORCBS} readOnly disabled/>
                    </div>
                    <strong>Crédito presumido</strong>
                    <div className="row g-1 pt-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="IBS CRÉD. PRES." name="NSI_IBSCREDITOPRES" value={registro.NSI_IBSCREDITOPRES} set={setRegistro} keyfilter="int" readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS CRÉD. PRES." name="NSI_ALIQIBSCREDPRES" value={registro.NSI_ALIQIBSCREDPRES} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS CRÉD. PRES." name="NSI_VALORIBSCREDPRES" value={registro.NSI_VALORIBSCREDPRES} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="IBS CRÉD. PRES. SUSP." name="NSI_VALORIBSCREDPRESSUS" value={registro.NSI_VALORIBSCREDPRESSUS} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                    </div>
                    <div className="row g-1 pt-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CBS CRÉD. PRES." name="NSI_CBSCREDITOPRES" value={registro.NSI_CBSCREDITOPRES} set={setRegistro} keyfilter="int" readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS CRÉD. PRES." name="NSI_ALIQCBSCREDPRES" value={registro.NSI_ALIQCBSCREDPRES} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS CRÉD. PRES." name="NSI_VALORCBSCREDPRES" value={registro.NSI_VALORCBSCREDPRES} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="CBS CRÉD. PRES. SUSP." name="NSI_VALORCBSCREDPRESSUS" value={registro.NSI_VALORCBSCREDPRESSUS} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                    </div>
                </PettTabPanel>
                <PettTabPanel header="IS">
                    <div className="row g-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CST IS" name="NSI_CSTIS" value={registro.NSI_CSTIS} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CLASS. TRIBUTÁRIA IS" name="NSI_CLASSTRIBIS" value={registro.NSI_CLASSTRIBIS} set={setRegistro} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IS" name="NSI_ALIQIS" value={registro.NSI_ALIQIS} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IS ESPECÍFICA" name="NSI_ALIQISESP" value={registro.NSI_ALIQISESP} set={setRegistro} minDigits={2} maxDigits={4} readOnly={desabilitado} disabled={desabilitado}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE IS" name="NSI_BASEIS" value={registro.NSI_BASEIS} readOnly disabled/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IS" name="NSI_VALORIS" value={registro.NSI_VALORIS} readOnly disabled/>
                    </div>
                </PettTabPanel>
            </PettTab>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettIf condicional={aberta}>
                        <PettButton caption="Salvar" icone="checkmark" click={() => salvar()} className="me-1"/>
                        <PettButton caption="Cancelar" icone="cancel" click={hCancelar} className="me-1"/>
                        <PettIf condicional={String(registro.NSI_CODIGO ?? '') !== ''}>
                            <PettButton caption="Excluir Item" icone="minus" click={hExcluir} className="ms-auto"/>
                        </PettIf>
                    </PettIf>
                    <PettIf condicional={!aberta}>
                        <PettButton caption="Fechar" icone="cancel" click={hCancelar}/>
                    </PettIf>
                </div>
            </PettModal.Footer>
        </PettModal>

        <CidadesLoc showModal={showCidadesLoc} onCloseModal={(data) => { selecionar(data, setRegistro, mapaCidades); setShowCidadesLoc(false); }}/>
        <IssLoc showModal={showIssLoc} onCloseModal={(data) => { selecionar(data, setRegistro, mapaIss); setShowIssLoc(false); }}/>
        <PaisesLoc showModal={showPaisesLoc} onCloseModal={(data) => { selecionar(data, setRegistro, mapaPaises); setShowPaisesLoc(false); }}/>
        <ProdutosLoc showModal={showProdutosLoc} onCloseModal={produtosLocClose}/>
        <PettIf condicional={showRegrasFiscaisLoc}>
            <RegrasFiscaisLoc showModal={showRegrasFiscaisLoc} onCloseModal={regrasFiscaisLocClose}/>
        </PettIf>
    </>
}

export default NfsesItens;

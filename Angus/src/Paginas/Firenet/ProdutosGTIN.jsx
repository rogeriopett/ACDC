//Atualizacoes:
//2026.12.08 - Criado a partir do FormProdutosGTIN do Firenet: consulta o codigo de barras na SEFAZ (op gtin de firenet/produtos, ACBrGTIN no
//             Phill) e mostra a descricao, o NCM e o CEST. Os botoes Atualizar Descricao/NCM/CEST devolvem o valor para a tela de Produtos,
//             que entra em edicao com o campo preenchido (o usuario salva), como no Firenet.
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { selectEstados } from '../../Combox';
import { tratarCatch } from '../../Funcoes';

// siglas das UFs (o selectEstados usa o codigo do IBGE como valor); vazio = a UF da empresa.
const selectUF = [ { value: '', label: 'UF DA EMPRESA' },
    ...selectEstados.filter((e) => e.value).map((e) => ({ value: e.label.substring(0, 2), label: e.label })) ];

// props: showModal, codigo (codigo de barras do produto), onCloseModal(campos): campos = { PRO_NOME } / { PRO_CLASSFISCAL } /
// { PRO_CEST } para aplicar no produto, ou null ao fechar.
function ProdutosGTIN(props) {
    const { showModal, codigo, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ filtro, setFiltro ] = useState({ CODIGO: '', UF: '' });
    const [ retorno, setRetorno ] = useState(null);
    const [ consultando, setConsultando ] = useState(false);

    // FormShow do Firenet: ja consulta ao abrir.
    useEffect(() => {
        if (!showModal) return;
        const inicial = { CODIGO: codigo ?? '', UF: '' };
        setFiltro(inicial);
        setRetorno(null);
        if (inicial.CODIGO) consultar(inicial);
        //eslint-disable-next-line
    }, [showModal]);

    async function consultar(dados = filtro) {
        if (!String(dados.CODIGO).trim()) { PettMensagem.aviso('Ooops!', 'Código de barras não informado.'); return; }
        setConsultando(true);
        setRetorno(null);
        const formData = new FormData();
        formData.set('op', 'gtin');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('CODIGO', dados.CODIGO);
        formData.set('UF', dados.UF);
        try {
            const response = await Api.post('firenet/produtos', formData);
            if (response.data.erro === 'S') throw response;
            setRetorno(response.data.msg);
        } catch (error) {
            tratarCatch('ProdutosGTIN gtin', error, logout);
        }
        setConsultando(false);
    }

    async function usar(campo, valor, rotulo) {
        if (!String(valor ?? '').trim()) { PettMensagem.aviso('Ooops!', rotulo + ' não informado(a) na consulta.'); return; }
        if (await PettMensagem.confirmar('Atualizar o produto', 'Atualizar ' + rotulo.toLowerCase() + ' do produto com "' + valor + '"? O produto fica em edição para você conferir e salvar.'))
            onCloseModal({ [campo]: valor });
    }

    const texto = retorno ? [
        'GTIN consultado: ' + retorno.GTIN + ' (UF ' + retorno.UF + ')',
        'Retorno..: ' + retorno.DHRESP,
        'Status...: ' + retorno.CSTAT,
        'Motivo...: ' + retorno.XMOTIVO,
        'Tipo GTIN: ' + retorno.TPGTIN,
        'Produto..: ' + retorno.XPROD,
        'NCM......: ' + retorno.NCM,
        'CEST.....: ' + retorno.CEST,
    ].join('\n') : '';

    return <>
        <PettModal show={showModal} title="Consulta Código GTIN" size="lg" fechar={false}>
            <div className="row g-1 mb-2">
                <PettFieldText size="col-md-5 col-12" label="CÓDIGO DE BARRAS" name="CODIGO" value={filtro.CODIGO} set={setFiltro} keyfilter="int" length="14"/>
                <PettFieldDrop size="col-md-4 col-8" label="UF EMITENTE" name="UF" value={filtro.UF} set={setFiltro} options={selectUF}/>
                <div className="col-md-3 col-4 d-flex align-items-end">
                    <PettButton caption={consultando ? 'Consultando...' : 'Consultar'} icone="search" click={() => consultar()} disabled={consultando}/>
                </div>
            </div>
            <PettIf condicional={!!retorno}>
                <div className="row g-1 mb-1 align-items-end">
                    <PettFieldText size="col-md-9 col-12" label="DESCRIÇÃO" name="XPROD" value={retorno?.XPROD ?? ''} readOnly disabled/>
                    <div className="col-md-3 col-12"><PettButton caption="Atualizar Descrição" icone="checkmark" click={() => usar('PRO_NOME', retorno?.XPROD, 'A descrição')}/></div>
                </div>
                <div className="row g-1 mb-1 align-items-end">
                    <PettFieldText size="col-md-9 col-12" label="CLASS. FISCAL (NCM)" name="NCM" value={retorno?.NCM ?? ''} readOnly disabled/>
                    <div className="col-md-3 col-12"><PettButton caption="Atualizar NCM" icone="checkmark" click={() => usar('PRO_CLASSFISCAL', retorno?.NCM, 'O NCM')}/></div>
                </div>
                <div className="row g-1 mb-2 align-items-end">
                    <PettFieldText size="col-md-9 col-12" label="CEST" name="CEST" value={retorno?.CEST ?? ''} readOnly disabled/>
                    <div className="col-md-3 col-12"><PettButton caption="Atualizar CEST" icone="checkmark" click={() => usar('PRO_CEST', retorno?.CEST, 'O CEST')}/></div>
                </div>
                <div className="border rounded p-2 small font-monospace" style={{ whiteSpace: 'pre-wrap', borderColor: 'var(--pett-color-border)' }}>{texto}</div>
            </PettIf>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal(null)} disabled={consultando}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default ProdutosGTIN;

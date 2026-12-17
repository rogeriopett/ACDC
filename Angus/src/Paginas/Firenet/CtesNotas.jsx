//Atualizacoes:
//2026.12.16 - Criado: nota do CT-e (FormConhecimentosNotas do Firenet), ops notainserir/notaatualizar/notaexcluir de firenet/ctes. Na
//             NF-e (tipo 2), o Phill tira da chave o CNPJ do emitente, o modelo, a serie e o numero.
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldMask } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { selectTipoNotaCte, selectTipoOutrosCte } from '../../Combox';
import { formatarDataFb, hoje, tratarCatch } from '../../Funcoes';

// padroes do TBCteNotasAfterInsert do Firenet.
const notaVazia = {
    CTN_CODIGO: '',
    CTN_TIPONOTA: '2 - NOTA FISCAL ELETRONICA',
    CTN_TIPOOUTROS: '00 - DECLARACAO',
    CTN_CHAVEACESSO: '',
    CTN_MODELO: 0,
    CTN_SERIE: 0,
    CTN_NUMERO: '',
    CTN_DTEMISSAO: hoje,
    CTN_CNPJREMETENTE: '',
    CTN_CFOP: '',
    CTN_BASEICMS: 0,
    CTN_TOTALICMS: 0,
    CTN_ALIQICMS: 0,
    CTN_BASEICMSST: 0,
    CTN_TOTALICMSST: 0,
    CTN_ALIQICMSST: 0,
    CTN_TOTALPRODUTOS: 0,
    CTN_VALORTOTAL: 0,
    CTN_PESO: 0,
    CTN_SUFRAMA: '',
    CTN_DESCRICAODOC: '',
};

// props: showModal, cte (CTE_CODIGO), nota (null = incluir), editavel e onCloseModal(cte atualizado | undefined).
function CtesNotas(props) {
    const { showModal, cte, nota, editavel, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ registro, setRegistro ] = useState(notaVazia);
    const inserindo = !nota;
    const tipo = String(registro.CTN_TIPONOTA ?? '').charAt(0);
    const disabled = !editavel;

    useEffect(() => {
        if (showModal) setRegistro(nota ? { ...notaVazia, ...nota } : notaVazia);
    }, [showModal, nota]);

    async function chamar(op) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('CTE_CODIGO', cte.CTE_CODIGO);
        formData.set('CTN_CODIGO', registro.CTN_CODIGO ?? '');
        if (op !== 'notaexcluir') {
            for (const campo in notaVazia) {
                if (campo === 'CTN_CODIGO') continue;
                formData.set(campo, campo === 'CTN_DTEMISSAO' ? formatarDataFb(registro[campo]) : (registro[campo] ?? ''));
            }
        }
        try {
            const response = await Api.post('firenet/ctes', formData);
            if (response.data.erro === 'S') throw response;
            onCloseModal(response.data.msg);
        } catch (error) {
            tratarCatch('CtesNotas ' + op, error, logout);
        }
    }

    async function excluir() {
        if (!await PettMensagem.confirmar('Eliminar a nota?', 'A nota ' + (registro.CTN_NUMERO ?? '') + ' será retirada do CT-e.')) return;
        chamar('notaexcluir');
    }

    return (
        <PettModal show={showModal} title={(inserindo ? 'Incluir nota no CT-e ' : 'Nota do CT-e ') + (cte?.CTE_CODIGO ?? '')} fechar={false} size="lg">
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-md-6 col-sm-12" label="TIPO DA NOTA" name="CTN_TIPONOTA" value={registro.CTN_TIPONOTA} set={setRegistro} options={selectTipoNotaCte} disabled={disabled}/>
                <PettIf condicional={tipo==='3'}>
                    <PettFieldDrop size="col-md-6 col-sm-12" label="TIPO DO DOCUMENTO" name="CTN_TIPOOUTROS" value={registro.CTN_TIPOOUTROS} set={setRegistro} options={selectTipoOutrosCte} disabled={disabled}/>
                </PettIf>
            </div>

            <PettIf condicional={tipo==='2'}>
                <div className="row g-1 mb-1">
                    <PettFieldMask size="col-12" label="CHAVE DE ACESSO DA NF-E" name="CTN_CHAVEACESSO" value={registro.CTN_CHAVEACESSO} set={setRegistro} mask="9999 9999 9999 9999 9999 9999 9999 9999 9999 9999 9999" disabled={disabled}/>
                </div>
                <div className="row g-1 mb-1">
                    <PettFieldText size="col-md-4 col-sm-6" label="CNPJ EMITENTE" name="CTN_CNPJREMETENTE" value={registro.CTN_CNPJREMETENTE} readOnly disabled/>
                    <PettFieldText size="col-md-2 col-sm-6" label="MODELO" name="CTN_MODELO" value={registro.CTN_MODELO} readOnly disabled/>
                    <PettFieldText size="col-md-2 col-sm-6" label="SÉRIE" name="CTN_SERIE" value={registro.CTN_SERIE} readOnly disabled/>
                    <PettFieldText size="col-md-4 col-sm-6" label="NÚMERO" name="CTN_NUMERO" value={registro.CTN_NUMERO} readOnly disabled/>
                </div>
            </PettIf>

            <PettIf condicional={tipo==='1'}>
                <div className="row g-1 mb-1">
                    <PettFieldText size="col-md-2 col-sm-4" label="MODELO" name="CTN_MODELO" value={registro.CTN_MODELO} set={setRegistro} keyfilter="int" length={2} disabled={disabled}/>
                    <PettFieldText size="col-md-2 col-sm-4" label="SÉRIE" name="CTN_SERIE" value={registro.CTN_SERIE} set={setRegistro} keyfilter="int" length={3} disabled={disabled}/>
                    <PettFieldText size="col-md-3 col-sm-4" label="NÚMERO" name="CTN_NUMERO" value={registro.CTN_NUMERO} set={setRegistro} keyfilter="int" length={9} disabled={disabled}/>
                    <PettFieldDate size="col-md-3 col-sm-6" label="EMISSÃO" name="CTN_DTEMISSAO" value={registro.CTN_DTEMISSAO} set={setRegistro} disabled={disabled}/>
                    <PettFieldText size="col-md-2 col-sm-6" label="CFOP" name="CTN_CFOP" value={registro.CTN_CFOP} set={setRegistro} keyfilter="int" length={4} disabled={disabled}/>
                </div>
                <div className="row g-1 mb-1">
                    <PettFieldMask size="col-md-4 col-sm-12" label="CNPJ EMITENTE" name="CTN_CNPJREMETENTE" value={registro.CTN_CNPJREMETENTE} set={setRegistro} mask="99.999.999/9999-99" disabled={disabled}/>
                </div>
                <div className="row g-1 mb-1">
                    <PettFieldMoney size="col-md-4 col-sm-6" label="BASE ICMS" name="CTN_BASEICMS" value={registro.CTN_BASEICMS} set={setRegistro} disabled={disabled}/>
                    <PettFieldFloat size="col-md-4 col-sm-6" label="ALÍQUOTA ICMS" name="CTN_ALIQICMS" value={registro.CTN_ALIQICMS} set={setRegistro} disabled={disabled}/>
                    <PettFieldMoney size="col-md-4 col-sm-6" label="TOTAL ICMS" name="CTN_TOTALICMS" value={registro.CTN_TOTALICMS} set={setRegistro} disabled={disabled}/>
                    <PettFieldMoney size="col-md-4 col-sm-6" label="BASE ICMS ST" name="CTN_BASEICMSST" value={registro.CTN_BASEICMSST} set={setRegistro} disabled={disabled}/>
                    <PettFieldFloat size="col-md-4 col-sm-6" label="ALÍQUOTA ICMS ST" name="CTN_ALIQICMSST" value={registro.CTN_ALIQICMSST} set={setRegistro} disabled={disabled}/>
                    <PettFieldMoney size="col-md-4 col-sm-6" label="TOTAL ICMS ST" name="CTN_TOTALICMSST" value={registro.CTN_TOTALICMSST} set={setRegistro} disabled={disabled}/>
                    <PettFieldMoney size="col-md-4 col-sm-6" label="TOTAL PRODUTOS" name="CTN_TOTALPRODUTOS" value={registro.CTN_TOTALPRODUTOS} set={setRegistro} disabled={disabled}/>
                </div>
            </PettIf>

            <PettIf condicional={tipo==='3'}>
                <div className="row g-1 mb-1">
                    <PettFieldText size="col-md-6 col-sm-12" label="DESCRIÇÃO DO DOCUMENTO" name="CTN_DESCRICAODOC" value={registro.CTN_DESCRICAODOC} set={setRegistro} length={100} disabled={disabled}/>
                    <PettFieldText size="col-md-3 col-sm-6" label="NÚMERO" name="CTN_NUMERO" value={registro.CTN_NUMERO} set={setRegistro} keyfilter="int" length={9} disabled={disabled}/>
                    <PettFieldDate size="col-md-3 col-sm-6" label="EMISSÃO" name="CTN_DTEMISSAO" value={registro.CTN_DTEMISSAO} set={setRegistro} disabled={disabled}/>
                </div>
            </PettIf>

            <div className="row g-1 mb-1">
                <PettFieldMoney size="col-md-4 col-sm-6" label="VALOR TOTAL" name="CTN_VALORTOTAL" value={registro.CTN_VALORTOTAL} set={setRegistro} disabled={disabled}/>
                <PettFieldFloat size="col-md-4 col-sm-6" label="PESO" name="CTN_PESO" value={registro.CTN_PESO} set={setRegistro} disabled={disabled}/>
                <PettFieldText size="col-md-4 col-sm-12" label="INSCRIÇÃO SUFRAMA" name="CTN_SUFRAMA" value={registro.CTN_SUFRAMA} set={setRegistro} length={9} disabled={disabled}/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Salvar"   icone="checkmark" click={() => chamar(inserindo ? 'notainserir' : 'notaatualizar')} condicional={editavel}/>
                    <PettButton caption="Eliminar" icone="trash_can" click={excluir} condicional={editavel && !inserindo}/>
                    <PettButton caption="Fechar"   icone="cancel"    click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    );
}

export default CtesNotas;

//Atualizacoes:
//2026.12.09 - Criado a partir do FormNfeReferenciadas do Firenet: inclui, altera e exclui uma nota referenciada da NF-e (ops
//             referenciadainserir, referenciadaatualizar e referenciadaexcluir de firenet/nfes). O tipo fica em pilulas e so os campos
//             dele aparecem; a chave de acesso e lida na tela (UF, emissao, CNPJ, modelo, serie e numero) e pode ser escolhida
//             entre as NF-e, compras e CT-e (NfesReferenciadasLoc).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettChips } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldGroup } from 'pett-componentes';
import { PettFieldMask } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldView } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import NfesReferenciadasLoc from './NfesReferenciadasLoc';
import { selectEstados } from '../../Combox';
import { tratarCatch } from '../../Funcoes';

export const tiposReferenciada = [
    { valor: 'NFE', rotulo: 'NF-e / NFC-e' },
    { valor: 'CTE', rotulo: 'CT-e' },
    { valor: 'NF',  rotulo: 'Nota modelo 1/1A ou 2' },
    { valor: 'NFP', rotulo: 'Nota de produtor' },
    { valor: 'CF',  rotulo: 'Cupom fiscal' },
];

const estados = selectEstados.filter(e => e.value !== '');
const siglaUF = (codigo) => (estados.find(e => e.value === String(codigo ?? ''))?.label ?? '').slice(0, 2);
const modelosNF  = [ { value: '01', label: '01 - NOTA FISCAL MODELO 1/1A' }, { value: '02', label: '02 - NOTA FISCAL MODELO 2' } ];
const modelosNFP = [ { value: '04', label: '04 - NOTA FISCAL DE PRODUTOR' }, { value: '01', label: '01 - NOTA FISCAL MODELO 1/1A' } ];
const modelosCF  = [ { value: '2D', label: '2D - ECF' }, { value: '2C', label: '2C - PDV' }, { value: '2B', label: '2B - MÁQUINA REGISTRADORA' } ];

export const formatarChave = (chave) => String(chave ?? '').replace(/(\d{4})(?=\d)/g, '$1 ');
const formatarCnpj = (c) => c.length === 14 ? `${c.slice(0,2)}.${c.slice(2,5)}.${c.slice(5,8)}/${c.slice(8,12)}-${c.slice(12)}` : c;

// partes da chave de acesso: cUF(2) AAMM(4) CNPJ/CPF(14) modelo(2) serie(3) numero(9) tpEmis(1) cNF(8) DV(1).
export function lerChave(chave) {
    const c = String(chave ?? '').replace(/\D/g, '');
    if (c.length !== 44) return null;
    return {
        uf: siglaUF(c.slice(0, 2)) || c.slice(0, 2),
        anoMes: c.slice(4, 6) + '/20' + c.slice(2, 4),
        emitente: formatarCnpj(c.slice(6, 20)),
        modelo: c.slice(20, 22),
        serie: String(Number(c.slice(22, 25))),
        numero: String(Number(c.slice(25, 34))),
    };
}

// texto curto da nota referenciada para a grade da NF-e.
export function resumoReferenciada(r) {
    if (r.NFR_TIPO === 'NFE' || r.NFR_TIPO === 'CTE') {
        const k = lerChave(r.NFR_CHAVEACESSO);
        return k ? `Mod. ${k.modelo} · Série ${k.serie} · Nº ${k.numero} · ${k.anoMes} · ${k.uf}` : '';
    }
    if (r.NFR_TIPO === 'CF') return `Mod. ${r.NFR_MODELO ?? ''} · ECF ${r.NFR_NUMERO ?? ''} · COO ${r.NFR_COO ?? ''}`;
    const am = String(r.NFR_ANOMES ?? '');
    return `Mod. ${r.NFR_MODELO ?? ''} · Série ${r.NFR_SERIE ?? ''} · Nº ${r.NFR_NUMERO ?? ''} · ${am.slice(2)}/20${am.slice(0, 2)} · ${siglaUF(r.NFR_ESTADOCODIGO)}`;
}

const vazio = {
    NFR_CODIGO: '', NFR_TIPO: 'NFE', NFR_CHAVEACESSO: '', NFR_ESTADOCODIGO: '', NFR_ANOMES: '', NFR_CNPJEMITENTE: '',
    NFR_CPFEMITENTE: '', NFR_IEEMITENTE: '', NFR_MODELO: '', NFR_SERIE: '', NFR_NUMERO: '', NFR_COO: '',
};

const modeloPadrao = { NF: '01', NFP: '04', CF: '2D' };

// props: nfe, referenciada (linha da grade ou null para incluir), editavel, showModal,
//        onCloseModal(lista) com a lista atualizada depois de gravar/excluir, ou onCloseModal() ao cancelar.
function NfesReferenciadas(props) {
    const { nfe, referenciada, editavel, showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ reg, setReg ] = useState(vazio);
    const [ showLoc, setShowLoc ] = useState(false);

    useEffect(() => {
        if (!showModal) return;
        if (referenciada) {
            const texto = (v) => (v === null || v === undefined) ? '' : String(v);
            const am = texto(referenciada.NFR_ANOMES);
            setReg({
                NFR_CODIGO: referenciada.NFR_CODIGO,
                NFR_TIPO: referenciada.NFR_TIPO || 'NFE',
                NFR_CHAVEACESSO: texto(referenciada.NFR_CHAVEACESSO),
                NFR_ESTADOCODIGO: texto(referenciada.NFR_ESTADOCODIGO),
                NFR_ANOMES: am.length === 4 ? am.slice(0, 2) + '/' + am.slice(2) : am,
                NFR_CNPJEMITENTE: texto(referenciada.NFR_CNPJEMITENTE),
                NFR_CPFEMITENTE: texto(referenciada.NFR_CPFEMITENTE),
                NFR_IEEMITENTE: texto(referenciada.NFR_IEEMITENTE),
                NFR_MODELO: texto(referenciada.NFR_MODELO),
                NFR_SERIE: texto(referenciada.NFR_SERIE),
                NFR_NUMERO: texto(referenciada.NFR_NUMERO),
                NFR_COO: texto(referenciada.NFR_COO),
            });
        } else {
            setReg(vazio);
        }
    }, [showModal, referenciada]);

    // trocar o tipo limpa os campos (DBComboBox1Click do Firenet) e sugere o modelo mais comum do tipo.
    function trocarTipo(tipo) {
        setReg({ ...vazio, NFR_CODIGO: reg.NFR_CODIGO, NFR_TIPO: tipo, NFR_MODELO: modeloPadrao[tipo] ?? '' });
    }

    async function executar(op, campos) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('NFE_CODIGO', nfe.NFE_CODIGO);
        Object.entries(campos).forEach(([ campo, valor ]) => formData.set(campo, valor ?? ''));
        try {
            const response = await Api.post('firenet/nfes', formData);
            if (response.data.erro === 'S') throw response;
            onCloseModal(response.data.msg ?? []);
        } catch (error) {
            tratarCatch('NfesReferenciadas ' + op, error, logout);
        }
    }

    function salvar() {
        executar(reg.NFR_CODIGO ? 'referenciadaatualizar' : 'referenciadainserir', reg);
    }

    async function excluir() {
        if (await PettMensagem.confirmar('Excluir a nota referenciada?', resumoReferenciada(referenciada ?? {})))
            executar('referenciadaexcluir', { NFR_CODIGO: reg.NFR_CODIGO });
    }

    const tipo = reg.NFR_TIPO;
    const porChave = tipo === 'NFE' || tipo === 'CTE';
    const documento = tipo === 'NF' || tipo === 'NFP';
    const chave = lerChave(reg.NFR_CHAVEACESSO);
    const digitosChave = String(reg.NFR_CHAVEACESSO ?? '').replace(/\D/g, '').length;
    const bloqueado = !editavel;

    return <>
        <PettModal show={showModal} title={reg.NFR_CODIGO ? 'Nota Referenciada' : 'Incluir Nota Referenciada'} size="lg" position="top" fechar={false}>
            <div className="mb-2 small text-muted">Tipo do documento referenciado</div>
            <PettChips className="mb-3" rotulo="Tipo do documento referenciado" opcoes={tiposReferenciada.map(t => ({ ...t, disabled: bloqueado && t.valor !== tipo }))}
                valor={tipo} onChange={trocarTipo}/>

            <PettIf condicional={porChave}>
                <div className="row g-1 mb-1 align-items-end">
                    <PettFieldText size="col-lg-9 col-12" label="CHAVE DE ACESSO" name="NFR_CHAVEACESSO" value={reg.NFR_CHAVEACESSO} set={setReg}
                        keyfilter="int" length={44} readOnly={bloqueado} disabled={bloqueado}/>
                    <PettIf condicional={!bloqueado}>
                        <div className="col-lg-3 col-12 d-flex">
                            <PettButton caption="Localizar" icone="search" className="flex-fill" click={() => setShowLoc(true)}/>
                        </div>
                    </PettIf>
                </div>
                <PettIf condicional={!!chave}>
                    <PettFieldGroup className="mt-2">
                        <PettFieldView size="col-md-2 col-4" label="UF" value={chave?.uf}/>
                        <PettFieldView size="col-md-2 col-4" label="EMISSÃO" value={chave?.anoMes}/>
                        <PettFieldView size="col-md-4 col-4" label="EMITENTE" value={chave?.emitente}/>
                        <PettFieldView size="col-md-1 col-4" label="MODELO" value={chave?.modelo}/>
                        <PettFieldView size="col-md-1 col-4" label="SÉRIE" value={chave?.serie}/>
                        <PettFieldView size="col-md-2 col-4" label="NÚMERO" value={chave?.numero}/>
                    </PettFieldGroup>
                </PettIf>
                <PettIf condicional={!chave && digitosChave > 0}>
                    <div className="small text-muted mt-1">{digitosChave} de 44 números.</div>
                </PettIf>
            </PettIf>

            <PettIf condicional={documento}>
                <div className="row g-1 mb-1">
                    <PettFieldDrop size="col-lg-6 col-12" label="MODELO" name="NFR_MODELO" value={reg.NFR_MODELO} set={setReg}
                        options={tipo === 'NF' ? modelosNF : modelosNFP} readOnly={bloqueado} disabled={bloqueado}/>
                    <PettFieldDrop size="col-lg-6 col-12" label="UF DO EMITENTE" name="NFR_ESTADOCODIGO" value={reg.NFR_ESTADOCODIGO} set={setReg}
                        options={estados} readOnly={bloqueado} disabled={bloqueado}/>
                </div>
                <div className="row g-1 mb-1">
                    <PettFieldMask size="col-lg-3 col-6" label="EMISSÃO (AA/MM)" name="NFR_ANOMES" value={reg.NFR_ANOMES} set={setReg} mask="99/99"
                        readOnly={bloqueado} disabled={bloqueado}/>
                    <PettFieldText size="col-lg-3 col-6" label="SÉRIE" name="NFR_SERIE" value={reg.NFR_SERIE} set={setReg} keyfilter="int" length={3}
                        readOnly={bloqueado} disabled={bloqueado}/>
                    <PettFieldText size="col-lg-3 col-6" label="NÚMERO" name="NFR_NUMERO" value={reg.NFR_NUMERO} set={setReg} keyfilter="int" length={9}
                        readOnly={bloqueado} disabled={bloqueado}/>
                </div>
                <div className="row g-1 mb-1">
                    <PettFieldMask size="col-lg-4 col-12" label={tipo === 'NFP' ? 'CNPJ DO PRODUTOR' : 'CNPJ DO EMITENTE'} name="NFR_CNPJEMITENTE" value={reg.NFR_CNPJEMITENTE}
                        set={setReg} mask="**.***.***/****-99" upper readOnly={bloqueado} disabled={bloqueado}/>
                    <PettIf condicional={tipo === 'NFP'}>
                        <PettFieldMask size="col-lg-4 col-6" label="OU CPF DO PRODUTOR" name="NFR_CPFEMITENTE" value={reg.NFR_CPFEMITENTE} set={setReg}
                            mask="999.999.999-99" readOnly={bloqueado} disabled={bloqueado}/>
                        <PettFieldText size="col-lg-4 col-6" label="INSCRIÇÃO ESTADUAL" name="NFR_IEEMITENTE" value={reg.NFR_IEEMITENTE} set={setReg} upper length={20}
                            readOnly={bloqueado} disabled={bloqueado}/>
                    </PettIf>
                </div>
            </PettIf>

            <PettIf condicional={tipo === 'CF'}>
                <div className="row g-1 mb-1">
                    <PettFieldDrop size="col-lg-6 col-12" label="MODELO" name="NFR_MODELO" value={reg.NFR_MODELO} set={setReg} options={modelosCF}
                        readOnly={bloqueado} disabled={bloqueado}/>
                    <PettFieldText size="col-lg-3 col-6" label="Nº DE ORDEM DO ECF" name="NFR_NUMERO" value={reg.NFR_NUMERO} set={setReg} keyfilter="int" length={3}
                        readOnly={bloqueado} disabled={bloqueado}/>
                    <PettFieldText size="col-lg-3 col-6" label="COO" name="NFR_COO" value={reg.NFR_COO} set={setReg} keyfilter="int" length={6}
                        readOnly={bloqueado} disabled={bloqueado}/>
                </div>
            </PettIf>

            <PettModal.Footer>
                <div className="w-100 d-flex gap-1">
                    <PettIf condicional={editavel && !!reg.NFR_CODIGO}>
                        <PettButton caption="Excluir" icone="trash_can" click={excluir}/>
                    </PettIf>
                    <div className="ms-auto d-flex gap-1">
                        <PettIf condicional={editavel}>
                            <PettButton caption="Salvar" icone="checkmark" click={salvar}/>
                        </PettIf>
                        <PettButton caption={editavel ? 'Cancelar' : 'Fechar'} icone="cancel" click={() => onCloseModal()}/>
                    </div>
                </div>
            </PettModal.Footer>
        </PettModal>

        <NfesReferenciadasLoc nfe={nfe} origem={tipo === 'CTE' ? 'CTE' : 'NFE'} showModal={showLoc}
            onCloseModal={(data) => { setShowLoc(false); if (data.LOC) setReg(prev => ({ ...prev, NFR_CHAVEACESSO: String(data.CHAVE ?? '').replace(/\D/g, '') })); }}/>
    </>
}

export default NfesReferenciadas;

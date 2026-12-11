//Atualizacoes:
//2026.12.09 - Criado a partir do FormNfeGerarBoletos do Firenet: boletos das contas a receber da NF-e finalizada (ops boletosreceber e
//             gerarboletos de firenet/nfes), individuais (um por parcela, com a opcao de passar o vencimento do fim de semana para a
//             segunda) ou um boleto so com vencimento e juros informados. Depois de gerar, como o Firenet: registrar na API do banco
//             (/boletosapi com a conta e os boletos marcados) e imprimir/enviar (BoletosSelecionar com os boletos ja selecionados).
import { useContext, useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';

import { PettAlert } from 'pett-componentes';
import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldCheck } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, CONTAS } from '../../Hooks/useLocalizar';
import ContasLoc from '../../Componentes/Localizadores/ContasLoc';
import BoletosSelecionar from './BoletosSelecionar';
import { formatarDataFb, formatarDataStr2, formatarMoeda, formatarMoedaStr, hojeMaisDias, tratarCatch } from '../../Funcoes';

const mapaConta = { CONTA: 'CON_CODIGO', CON_NOME: 'CON_NOME' };
const opcoesIniciais = () => ({
    CONTA: '', CON_NOME: '', INDIVIDUAL: true, DIAUTIL: false,
    VENCIMENTO: formatarDataFb(new Date()), JUROSAPOS: formatarDataFb(hojeMaisDias(1)),
});

// props: nfe ({ NFE_CODIGO, NFE_NOME }), showModal, onCloseModal()
function NfesGerarBoletos(props) {
    const { nfe, showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const navigate = useNavigate();
    const [ receber, setReceber ] = useState([]);
    const [ total, setTotal ] = useState(0);
    const [ opcoes, setOpcoes ] = useState(opcoesIniciais);
    const [ gerados, setGerados ] = useState(null);     // { BOLETOS, CON_CODIGO, CON_NOME } depois de gerar
    const [ processando, setProcessando ] = useState(false);
    const [ showContasLoc, setShowContasLoc ] = useState(false);
    const [ showSelecionar, setShowSelecionar ] = useState(false);

    async function chamar(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('NFE_CODIGO', nfe.NFE_CODIGO);
        Object.entries(campos).forEach(([ campo, valor ]) => formData.set(campo, valor ?? ''));
        const response = await Api.post('firenet/nfes', formData);
        if (response.data.erro === 'S') throw response;
        return response.data.msg;
    }

    useEffect(() => {
        if (!showModal) return;
        setReceber([]);
        setTotal(0);
        setGerados(null);
        setOpcoes(opcoesIniciais());
        (async () => {
            try {
                const dados = await chamar('boletosreceber');
                setReceber(dados?.RECEBER ?? []);
                setTotal(Number(dados?.TOTAL ?? 0));
                if (dados?.CON_CODIGO) setOpcoes(prev => ({ ...prev, CONTA: String(dados.CON_CODIGO), CON_NOME: dados.CON_NOME ?? '' }));
            } catch (error) {
                tratarCatch('NfesGerarBoletos boletosreceber', error, logout);
                onCloseModal();
            }
        })();
        //eslint-disable-next-line
    }, [showModal]);

    const jaGerou = receber.some(r => Number(r.BOLETOS ?? 0) > 0);

    async function gerar() {
        if (!opcoes.CONTA || !opcoes.CON_NOME) { PettMensagem.aviso('Atenção', 'Selecione a conta bancária.'); return; }
        if (receber.length === 0) { PettMensagem.aviso('Atenção', 'Nenhuma conta a receber em aberto para gerar boleto.'); return; }
        if (jaGerou && !await PettMensagem.confirmar('Gerar novamente?', 'Já foram gerados boletos desta NF-e. Deseja gerar novamente?')) return;
        const quantos = opcoes.INDIVIDUAL ? receber.length + ' boleto(s), um por parcela' : 'um boleto com as ' + receber.length + ' parcela(s)';
        if (!await PettMensagem.confirmar('Gerar boletos?', 'Confirma a geração de ' + quantos + ' na conta ' + opcoes.CON_NOME + '?')) return;
        setProcessando(true);
        try {
            const dados = await chamar('gerarboletos', {
                CONTA: opcoes.CONTA,
                INDIVIDUAL: opcoes.INDIVIDUAL ? 'S' : 'N',
                DIAUTIL: opcoes.DIAUTIL ? 'S' : 'N',
                VENCIMENTO: opcoes.INDIVIDUAL ? '' : formatarDataFb(opcoes.VENCIMENTO),
                JUROSAPOS: opcoes.INDIVIDUAL ? '' : formatarDataFb(opcoes.JUROSAPOS),
                REGERAR: jaGerou ? 'S' : 'N',
            });
            setGerados(dados);
        } catch (error) {
            tratarCatch('NfesGerarBoletos gerarboletos', error, logout);
        }
        setProcessando(false);
    }

    // como o FormBoletosAPIRegistro aberto pelo Firenet: a tela da API com a conta e os boletos gerados ja marcados.
    function registrarNoBanco() {
        const codigos = (gerados?.BOLETOS ?? []).map(b => b.BOL_CODIGO).join(',');
        navigate('/boletosapi?conta=' + gerados.CON_CODIGO + '&nome=' + encodeURIComponent(gerados.CON_NOME ?? '') + '&codigos=' + codigos);
    }

    return <>
        <PettModal show={showModal && !showSelecionar} title={'Gerar Boletos - NF-e ' + (nfe?.NFE_CODIGO ?? '')} size="lg" position="top" fechar={false}>
            <PettIf condicional={!gerados}>
                <div className="mb-2">Contas a receber em aberto de <strong>{nfe?.NFE_NOME}</strong>:</div>
                <PettGrid listagem={receber} scrollHeight="35vh" emptyMessage="Nenhuma conta a receber em aberto desta NF-e.">
                    <PettColumn field="REE_NUMDOCTO" header="Documento"></PettColumn>
                    <PettColumn field="REE_DTVENCIMENTO" header="Vencimento" body={(r) => formatarDataStr2(r, 'REE_DTVENCIMENTO')} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="REE_VALOR" header="Valor" body={(r) => formatarMoeda(r, 'REE_VALOR')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="REE_VALORACESSORIAS" header="Acessórias" body={(r) => formatarMoeda(r, 'REE_VALORACESSORIAS')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="BOLETOS" header="Boleto" align="center" alignHeader="center"
                        body={(r) => Number(r.BOLETOS ?? 0) > 0 ? <PettBadge variant="orange" outline contador={false}>JÁ GERADO</PettBadge> : null}></PettColumn>
                </PettGrid>
                <div className="d-flex justify-content-end mt-2 mb-3">Total: <strong className="ms-2">{formatarMoedaStr(total)}</strong></div>

                <PettIf condicional={jaGerou}>
                    <PettAlert variant="orange" className="mb-3">Já foram gerados boletos para estas contas a receber. Gerar de novo cria boletos novos e liga as contas a eles.</PettAlert>
                </PettIf>

                <div className="row g-1 mb-1">
                    <PettFieldLoc size="col-lg-2 col-4" label="CONTA" name="CONTA" value={opcoes.CONTA} set={setOpcoes} keyfilter="int"
                        onClick={() => setShowContasLoc(true)} onBlur={(e) => localizar(CONTAS, e.target.value, setOpcoes, mapaConta)}/>
                    <PettFieldText size="col-lg-10 col-8" label="NOME DA CONTA" name="CON_NOME" value={opcoes.CON_NOME} readOnly disabled/>
                </div>
                <div className="row g-1 mb-1">
                    <PettFieldCheck size="col-12" label="Um boleto para cada parcela" name="INDIVIDUAL" value={!!opcoes.INDIVIDUAL} set={setOpcoes}/>
                    <PettIf condicional={opcoes.INDIVIDUAL}>
                        <PettFieldCheck size="col-12" label="Vencimento no sábado ou domingo passa para a segunda-feira" name="DIAUTIL" value={!!opcoes.DIAUTIL} set={setOpcoes}/>
                    </PettIf>
                </div>
                <PettIf condicional={!opcoes.INDIVIDUAL}>
                    <div className="row g-1 mb-1">
                        <PettFieldDate size="col-lg-3 col-6" label="VENCIMENTO" name="VENCIMENTO" value={opcoes.VENCIMENTO} set={setOpcoes}/>
                        <PettFieldDate size="col-lg-3 col-6" label="JUROS APÓS" name="JUROSAPOS" value={opcoes.JUROSAPOS} set={setOpcoes}/>
                    </div>
                </PettIf>
            </PettIf>

            <PettIf condicional={!!gerados}>
                <PettAlert variant="green" className="mb-3">
                    {(gerados?.BOLETOS ?? []).length === 1 ? 'Boleto gerado' : (gerados?.BOLETOS ?? []).length + ' boletos gerados'} na conta {gerados?.CON_NOME}.
                    Agora você pode registrá-los no banco e imprimir ou enviar ao cliente.
                </PettAlert>
                <PettGrid listagem={gerados?.BOLETOS ?? []} scrollHeight="35vh">
                    <PettColumn field="BOL_CODIGO" header="Boleto" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="BOL_NOME" header="Cliente"></PettColumn>
                    <PettColumn field="BOL_DTVENCIMENTO" header="Vencimento" body={(r) => formatarDataStr2(r, 'BOL_DTVENCIMENTO')} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="BOL_VALORTOTAL" header="Valor" body={(r) => formatarMoeda(r, 'BOL_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
                </PettGrid>
            </PettIf>

            <PettModal.Footer>
                <div className="w-100 d-flex flex-wrap justify-content-end gap-1">
                    <PettIf condicional={!gerados}>
                        <PettButton caption={processando ? 'Gerando...' : 'Gerar Boletos'} icone={processando ? 'loading_white' : 'checkmark'} animado={processando}
                            disabled={processando || receber.length === 0} click={gerar}/>
                        <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()} disabled={processando}/>
                    </PettIf>
                    <PettIf condicional={!!gerados}>
                        <PettButton caption="Registrar no Banco" icone="upload_to_cloud" click={registrarNoBanco}/>
                        <PettButton caption="Imprimir / Enviar" icone="print" click={() => setShowSelecionar(true)}/>
                        <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal()}/>
                    </PettIf>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ContasLoc showModal={showContasLoc} onCloseModal={(data) => { selecionar(data, setOpcoes, mapaConta); setShowContasLoc(false); }}/>
        <PettIf condicional={showSelecionar}>
            <BoletosSelecionar showModal={showSelecionar} iniciais={gerados?.BOLETOS ?? []} onCloseModal={() => setShowSelecionar(false)}/>
        </PettIf>
    </>
}

export default NfesGerarBoletos;

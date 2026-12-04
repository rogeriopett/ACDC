//Atualizacoes:
//2026.12.01 - Criado: inclusao de contas a receber no boleto (FormBoletosItens do Firenet; ops receber e incluiritens do Phill).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { formatarDataFb, formatarDataStr2, formatarMoeda, formatarMoedaStr, primeiroDiaMes, tratarCatch, ultimoDiaMes } from '../../Funcoes';

// props: boleto (BOL_CODIGO, BOL_CLIENTE, BOL_NOME); onCloseModal(registro) devolve o boleto atualizado, ou nada ao cancelar.
function BoletosItens(props) {
    const { showModal, boleto, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ filtros, setFiltros ] = useState({
        REE_CODIGO: '',
        REE_NUMDOCTO: '',
        REE_VALOR: '',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
    });
    const [ contas, setContas ] = useState([]);
    const [ marcadas, setMarcadas ] = useState([]);
    const [ carregando, setCarregando ] = useState(false);

    useEffect(() => {
        pesquisar();
    }, []);

    // contas a receber em aberto do cliente do boleto (op receber).
    async function pesquisar() {
        const formData = new FormData();
        formData.set('op', 'receber');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('BOL_CLIENTE', boleto.BOL_CLIENTE ?? '');
        formData.set('REE_CODIGO', filtros.REE_CODIGO);
        formData.set('REE_NUMDOCTO', filtros.REE_NUMDOCTO);
        formData.set('REE_VALOR', filtros.REE_VALOR);
        formData.set('datainicial', formatarDataFb(filtros.DATAINICIAL));
        formData.set('datafinal', formatarDataFb(filtros.DATAFINAL));
        setCarregando(true);
        try {
            const response = await Api.post('firenet/boletos', formData);
            if (response.data.erro === 'S') throw response;
            setContas(response.data.msg || []);
            setMarcadas([]);
        } catch (error) {
            tratarCatch('BoletosItens receber', error, logout);
        } finally {
            setCarregando(false);
        }
    }

    function marcar(codigo, valor) {
        setMarcadas(prev => valor ? [...prev.filter(c => c !== codigo), codigo] : prev.filter(c => c !== codigo));
    }

    const marcarTodas = () => setMarcadas(contas.map(c => c.REE_CODIGO));
    const inverter = () => setMarcadas(contas.filter(c => !marcadas.includes(c.REE_CODIGO)).map(c => c.REE_CODIGO));

    const total = contas.filter(c => marcadas.includes(c.REE_CODIGO))
                        .reduce((soma, c) => soma + (Number(c.REE_VALOR) || 0) + (Number(c.REE_VALORACESSORIAS) || 0), 0);

    async function incluir() {
        if (marcadas.length === 0) {
            PettMensagem.aviso('Atenção', 'Nenhuma conta selecionada.');
            return;
        }
        const confirmou = await PettMensagem.confirmar('Incluir no boleto?', 'Você tem '+marcadas.length+' conta(s) selecionada(s). Incluir no boleto?');
        if (!confirmou) return;

        const formData = new FormData();
        formData.set('op', 'incluiritens');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('BOL_CODIGO', boleto.BOL_CODIGO);
        formData.set('RECEBER', marcadas.join(','));
        PettMensagem.carregando('Processando...', 'Incluindo as contas no boleto...');
        try {
            const response = await Api.post('firenet/boletos', formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            if (response.data.aviso) PettMensagem.sucesso('Yessss!', response.data.aviso);
            onCloseModal(response.data.msg);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('BoletosItens incluir', error, logout);
        }
    }

    // o clique no switch nao chega na linha.
    const bodyMarcar = (rowData) => (
        <div className="d-flex justify-content-center" onClick={(e) => e.stopPropagation()}>
            <PettSwitch checked={marcadas.includes(rowData.REE_CODIGO)} onChange={(e) => marcar(rowData.REE_CODIGO, e.value === true)}/>
        </div>
    );

    return (
        <PettModal show={showModal} title={'Incluir Itens no Boleto '+boleto.BOL_CODIGO+' - '+(boleto.BOL_NOME || '')} fechar={false} size="lg">
            <div className="row g-1 mb-1">
                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="REE_CODIGO" value={filtros.REE_CODIGO} set={setFiltros} keyfilter="int"/>
                <PettFieldText size="col-lg-3 col-md-3 col-sm-6" label="NÚM. DOCTO" name="REE_NUMDOCTO" value={filtros.REE_NUMDOCTO} set={setFiltros}/>
                <PettFieldText size="col-lg-2 col-md-2 col-sm-4" label="VALOR" name="REE_VALOR" value={filtros.REE_VALOR} set={setFiltros}/>
                <PettFieldDate size="col-lg-2 col-md-2 col-sm-4" label="VENCTO DE" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-lg-2 col-md-2 col-sm-4" label="VENCTO ATÉ" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
            </div>
            <div className="d-flex gap-1 mb-2">
                <PettButton caption="Pesquisar" icone="search" click={pesquisar} disabled={carregando}/>
                <PettButton caption="Marcar Todas" icone="checkmark" click={marcarTodas} disabled={contas.length===0}/>
                <PettButton caption="Inverter" icone="reset" click={inverter} disabled={contas.length===0}/>
            </div>

            <PettGrid listagem={contas} scrollHeight="50vh" emptyMessage={carregando ? 'Pesquisando...' : 'Nenhuma conta a receber em aberto para este cliente.'}>
                <PettColumn header="" body={bodyMarcar} align="center"></PettColumn>
                <PettColumn field="REE_CODIGO" header="Código" sortable></PettColumn>
                <PettColumn field="REE_TIPODOCTO" header="Tipo Docto." sortable></PettColumn>
                <PettColumn field="REE_NUMDOCTO" header="Núm. Docto." sortable></PettColumn>
                <PettColumn field="REE_PARCELANUM" header="Parcela" body={(rowData) => (rowData.REE_PARCELANUM ?? '')+'/'+(rowData.REE_PARCELAQTDE ?? '')} align="center" alignHeader="center"></PettColumn>
                <PettColumn field="REE_DTVENCIMENTO" header="Vencimento" body={(rowData) => formatarDataStr2(rowData,'REE_DTVENCIMENTO')} sortable align="center" alignHeader="center"></PettColumn>
                <PettColumn field="REE_VALOR" header="Valor" body={(rowData) => formatarMoeda(rowData,'REE_VALOR')} sortable align="right" alignHeader="right"></PettColumn>
                <PettColumn field="REE_BOLETO" header="Boleto" sortable></PettColumn>
                <PettColumn field="CON_NOME" header="Conta" sortable></PettColumn>
            </PettGrid>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-between align-items-center gap-1">
                    <span>{marcadas.length} selecionada(s): <strong>{formatarMoedaStr(total)}</strong></span>
                    <div className="d-flex gap-1">
                        <PettButton caption="Incluir" icone="checkmark" click={incluir} disabled={marcadas.length===0}/>
                        <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                    </div>
                </div>
            </PettModal.Footer>
        </PettModal>
    );
}

export default BoletosItens;

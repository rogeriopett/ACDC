//Atualizacoes:
//2026.11.29 - Criado: relatorios de metas do Firenet (MetasRel, rel01 e rel02 do Phill).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, VENDEDORES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const mapaVendedores = { MET_VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

// mesma ordem do MetasRel do Firenet (os dois usam os mesmos filtros).
const relatorios = [
    { value: 'rel01', label: '01 - Metas' },
    { value: 'rel02', label: '02 - Metas por vendedor analítico' },
];

const selectStatus = [
    { value: 'TODAS', label: 'TODAS' },
    { value: 'ABERTAS', label: 'ABERTAS' },
    { value: 'BAIXADAS', label: 'BAIXADAS' },
];

// o periodo vale para a data de cadastro ou para a data de baixa da meta.
const selectTipoData = [
    { value: 'DATA CADASTRO', label: 'DATA CADASTRO' },
    { value: 'DATA BAIXA', label: 'DATA BAIXA' },
];

function MetasRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/metas', 'MetasRel imprimir');
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        MET_STATUS: 'TODAS',
        TIPODATA: 'DATA CADASTRO',
        MET_VENDEDOR: '',
        VEN_NOME: '',
    });

    function gerar() {
        // op = rel01/rel02 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: filtros.CODIGO,
            datainicial: formatarDataFb(filtros.DATAINICIAL),
            datafinal: formatarDataFb(filtros.DATAFINAL),
            MET_STATUS: filtros.MET_STATUS,
            TIPODATA: filtros.TIPODATA,
            MET_VENDEDOR: filtros.MET_VENDEDOR,
            VEN_NOME: filtros.VEN_NOME,
        });
    }

    return <>
        <PettModal show={showModal} title="Relatórios de Metas" fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
                <PettFieldDrop size="col-6" label="STATUS" name="MET_STATUS" value={filtros.MET_STATUS} set={setFiltros} options={selectStatus}/>
                <PettFieldDrop size="col-6" label="PERÍODO POR" name="TIPODATA" value={filtros.TIPODATA} set={setFiltros} options={selectTipoData}/>
                <PettFieldDate size="col-6" label="DATA INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-6" label="DATA FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>

                <PettFieldLoc size="col-3" label="VENDEDOR" name="MET_VENDEDOR" value={filtros.MET_VENDEDOR} set={setFiltros} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaVendedores)}/>
                <PettFieldText size="col-9" label="NOME VENDEDOR" name="VEN_NOME" value={filtros.VEN_NOME} readOnly disabled/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { selecionar(data, setFiltros, mapaVendedores); setShowVendedoresLoc(false); }}/>
    </>
}

export default MetasRel;

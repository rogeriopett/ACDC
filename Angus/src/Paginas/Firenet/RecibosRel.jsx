//Atualizacoes:
//2026.11.29 - Criado: relatorio de recibos do Firenet (RecibosRel: recibos emitidos no periodo, rel01 do Phill).
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useRelatorio } from '../../Hooks/useRelatorio';
import { formatarDataFb, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

function RecibosRel(props) {
    const { showModal, onCloseModal } = props;
    const { imprimir } = useRelatorio('firenet/recibos', 'RecibosRel imprimir');
    const [ filtros, setFiltros ] = useState({
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
    });

    function gerar() {
        // op = rel01 (o useRelatorio manda op=relatorio, e o campo op daqui substitui).
        imprimir({
            op: 'rel01',
            datainicial: formatarDataFb(filtros.DATAINICIAL),
            datafinal: formatarDataFb(filtros.DATAFINAL),
        });
    }

    return <>
        <PettModal show={showModal} title="Recibos Emitidos no Período" fechar={false} size="sm">
            <div className="row g-1">
                <PettFieldDate size="col-6" label="DATA INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-6" label="DATA FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default RecibosRel;

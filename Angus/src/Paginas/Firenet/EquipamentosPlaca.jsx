//Atualizacoes:
//2026.12.18 - Criado a partir do FormConsultarPlaca do Firenet (op consultarplaca de firenet/equipamentos, API Brasil):
//             consulta a placa e mostra os dados do veiculo e os equipamentos que ja tem a placa. Com a prop cadastrar
//             (aberto pela inclusao/edicao do equipamento), mostra o botao Cadastrar Placa, que leva os dados para o cadastro.
//2026.12.18 - Mascara AAA9A99 na placa (a do MaskEdit1 do Firenet; a 5a posicao aceita numero, para a placa antiga).
//2026.12.18 - Renavam e Info (Edit8/Edit9 do Firenet) e o 'Mostrar retorno do webservice' (CheckBox1).
//2026.12.18 - Campo da placa por cima da imagem da placa Mercosul, na fonte FE-Font em preto (EquipamentosPlaca.css).
//2026.12.18 - O conteudo foi para o PlacaConsulta e a consulta para o hook useConsultaPlaca, que a tela ConsultarPlaca tambem usa.
import { useEffect } from 'react';

import { PettButton } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useConsultaPlaca } from '../../Hooks/useConsultaPlaca';
import PlacaConsulta from './PlacaConsulta';

// props: showModal, onCloseModal, placa (inicial), codigo (EQP_CODIGO do cadastro, fica fora da lista de cadastrados),
// cadastrar(dados) opcional e abrir(item) opcional (clique num equipamento que ja tem a placa).
function EquipamentosPlaca(props) {
    const { showModal, onCloseModal, cadastrar, abrir } = props;
    const consulta = useConsultaPlaca(props.codigo);
    const { placa, veiculo, consultando, consultar, iniciar } = consulta;

    useEffect(() => {
        if (showModal) iniciar(props.placa);
        //eslint-disable-next-line
    }, [showModal]);

    function hCadastrar() {
        cadastrar(veiculo);
        onCloseModal();
    }

    function hAbrir(item) {
        if (!abrir) return;
        abrir(item);
        onCloseModal();
    }

    return <>
        <PettModal show={showModal} size="lg" position="top" title="Consultar Placa" onHide={onCloseModal}>
            <PlacaConsulta consulta={consulta} abrir={abrir ? hAbrir : undefined}/>

            <PettModal.Footer>
                <PettButton caption="Cadastrar Placa" icone="checkmark" click={hCadastrar} condicional={!!cadastrar} disabled={!veiculo}/>
                <PettButton caption={consultando ? 'Consultando...' : 'Consultar'} icone="search" click={consultar} disabled={consultando || !placa.PLACA}/>
                <PettButton caption="Fechar" icone="cancel" click={onCloseModal}/>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default EquipamentosPlaca;

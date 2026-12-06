// ai_activations — pure Redblue neural network activation functions.
//
// Every public function accepts either a single finite number or a non-empty
// list of finite numbers (elementwise) unless noted otherwise. Inputs are never
// modified. Invalid input fails through Redblue's normal runtime assertion path
// so callers can recover with try/catch.
//
// Numerical stability:
//   sigmoid and tanh avoid exp overflow by only exponentiating non-positive
//   arguments. softmax subtracts the maximum score before exponentiating and
//   clamps vanishing contributions, which is the standard stable formulation.
//
// Ported conventions:
//   PyTorch activation semantics     BSD-3-Clause  https://pytorch.org
//   SciPy special.softmax            BSD-3-Clause  https://scipy.org
//   NumPy argmax tie handling        BSD-3-Clause  https://numpy.org
module ai_activations
    to _aa_fail(reason)
        assert(no, "ai_activations: " + reason)
        give back nothing
    end
    to _aa_is_number_vector(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        for each aa_inv_item in value
            if not is_number(aa_inv_item) then
                give back no
            end
        end
        give back yes
    end
    to _aa_vector(value, label)
        if not _aa_is_number_vector(value) then
            _aa_fail(label + " must be a non-empty list of numbers")
        end
        set aa_vec_out to []
        for each aa_vec_item in value
            set aa_vec_out to push(aa_vec_out, aa_vec_item)
        end
        give back aa_vec_out
    end
    to _aa_number(value, label)
        if not is_number(value) then
            _aa_fail(label + " must be a number")
        end
        give back value
    end
    to _aa_activate_scalar(value, mode, alpha)
        if mode is "relu" then
            if value > 0 then
                give back value
            end
            give back 0
        end
        if mode is "leaky_relu" then
            if value > 0 then
                give back value
            end
            give back alpha * value
        end
        if mode is "sigmoid" then
            if value >= 0 then
                set aa_as_z to math.exp(- value)
                give back 1 / (1 + aa_as_z)
            end
            set aa_as_z to math.exp(value)
            give back aa_as_z / (1 + aa_as_z)
        end
        if value is 0 then
            give back 0
        end
        set aa_as_e to math.exp(- math.abs(value))
        set aa_as_e2 to aa_as_e * aa_as_e
        if value > 0 then
            give back (1 - aa_as_e2) / (1 + aa_as_e2)
        end
        give back (aa_as_e2 - 1) / (1 + aa_as_e2)
    end
    to _aa_activate(value, mode, alpha)
        if is_list(value) then
            set aa_act_vec to _aa_vector(value, "input")
            set aa_act_out to []
            for each aa_act_item in aa_act_vec
                set aa_act_out to push(aa_act_out, _aa_activate_scalar(aa_act_item, mode, alpha))
            end
            give back aa_act_out
        end
        set aa_act_scalar to _aa_number(value, "input")
        give back _aa_activate_scalar(aa_act_scalar, mode, alpha)
    end
    to relu(value)
        give back _aa_activate(value, "relu", 0)
    end
    to leaky_relu(value, alpha)
        set aa_lr_alpha to 0.01
        if alpha is not nothing then
            if not is_number(alpha) then
                _aa_fail("alpha must be a number")
            end
            if alpha < 0 then
                _aa_fail("alpha must not be negative")
            end
            set aa_lr_alpha to alpha
        end
        give back _aa_activate(value, "leaky_relu", aa_lr_alpha)
    end
    to sigmoid(value)
        give back _aa_activate(value, "sigmoid", 0)
    end
    to tanh(value)
        give back _aa_activate(value, "tanh", 0)
    end
    to softmax(value)
        set aa_sm_vec to _aa_vector(value, "input")
        set aa_sm_max to aa_sm_vec[0]
        for each aa_sm_item in aa_sm_vec
            if aa_sm_item > aa_sm_max then
                set aa_sm_max to aa_sm_item
            end
        end
        set aa_sm_exps to []
        set aa_sm_total to 0
        for each aa_sm_item in aa_sm_vec
            set aa_sm_exp to 0
            if aa_sm_item >= aa_sm_max - 745 then
                set aa_sm_exp to math.exp(aa_sm_item - aa_sm_max)
            end
            set aa_sm_exps to push(aa_sm_exps, aa_sm_exp)
            set aa_sm_total to aa_sm_total + aa_sm_exp
        end
        if aa_sm_total is 0 then
            _aa_fail("softmax normalization sum must be positive")
        end
        set aa_sm_out to []
        for each aa_sm_exp in aa_sm_exps
            set aa_sm_out to push(aa_sm_out, aa_sm_exp / aa_sm_total)
        end
        give back aa_sm_out
    end
    to argmax(value)
        set aa_am_vec to _aa_vector(value, "input")
        set aa_am_best to 0
        set aa_am_index to 1
        while aa_am_index < length(aa_am_vec)
            if aa_am_vec[aa_am_index] > aa_am_vec[aa_am_best] then
                set aa_am_best to aa_am_index
            end
            set aa_am_index to aa_am_index + 1
        end
        give back aa_am_best
    end
    export all
end

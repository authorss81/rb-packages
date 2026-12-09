import crypto_ed25519 to E
set four to [4,0,0,0,0,0,0,0,0,0,0]
set inv to E._ce_f_inv(four)
say inv
say E._ce_f_mul(four, inv)
set id to E._ce_point_identity()
set bp to E._ce_basepoint()
set sum to E._ce_point_add(id, bp)
say sum[0]
say E._ce_f_mul(four, bp[0])
say sum[1]
say E._ce_f_mul(four, bp[1])
say sum[2]
say sum[3]
say E._ce_f_mul(four, bp[3])
say hex.encode(E._ce_point_encode(sum))
